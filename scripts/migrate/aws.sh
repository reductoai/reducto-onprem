#!/usr/bin/env bash
# Adopts a deployment made by the legacy reducto-onprem-infra root into
# terraform/aws, as far as Terraform's own blocks can't: see migrations.tf for
# the address moves and the namespace import.
#
# Run it from the repository root after `terraform -chdir=terraform/aws init`
# points at the legacy deployment's state (the same backend, or a copy of it
# for a rehearsal). It:
#
#   1. backs up the state into a mode-0700 work directory
#   2. swaps the legacy kubectl provider in state (gavinbunney -> alekc)
#   3. writes migration.auto.tfvars with the inputs that keep the legacy shape:
#      the add-ons the state has, the RDS Proxy security group name, the EKS
#      endpoint access, the system node AMI release and the chart version
#   4. adds a temporary migration_import.tf that imports the reducto namespace
#      the legacy Helm release created (import blocks only work in the root, so
#      it can't live in migrations.tf), and removes it on exit
#   5. saves a plan with the legacy tfvars and checks it with
#      scripts/migrate/assert_plan.py
#
# Steps 2-5 always run first on a copy of the root and the state in the work
# directory, so the real state and terraform/aws aren't changed; by default
# that's all it does (a dry run). With --apply, once the copy's plan passes the
# check, steps 2-5 run again on the real root, and only that checked plan is
# applied. Before each change to real state the script prints the exact
# command and waits for a typed "yes"; there's no flag to skip that.
#
# With --apply it also keeps a backup of the state from before the migration
# in ~/.local/state/reducto-migrate (or $REDUCTO_MIGRATE_BACKUP_DIR) and prints
# the command that restores it. If a run stops partway, run the same command
# again: the moves and the provider swap are idempotent, and the restore
# command still points at the backup from before the first run.
#
# Usage:
#   scripts/migrate/aws.sh --legacy-tfvars PATH [--apply]

set -euo pipefail
source "$(dirname "$0")/lib.sh"

ROOT_DIR="terraform/aws"
ASSERT="scripts/migrate/assert_plan.py"
ALLOW_CREATES="tests/migration/expected-creates/aws.txt"
LEGACY_KUBECTL="registry.terraform.io/gavinbunney/kubectl"
NEW_KUBECTL="registry.terraform.io/alekc/kubectl"

legacy_tfvars=""
apply=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --legacy-tfvars) legacy_tfvars="$2"; shift 2 ;;
    --apply) apply=true; shift ;;
    -h | --help) sed -n '2,35p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
[[ -n "$legacy_tfvars" ]] || { echo "--legacy-tfvars is required" >&2; exit 2; }
[[ -f "$legacy_tfvars" ]] || { echo "no such file: $legacy_tfvars" >&2; exit 2; }
[[ -f "$ROOT_DIR/migrations.tf" ]] || { echo "run this from the repository root" >&2; exit 2; }
legacy_tfvars="$(cd "$(dirname "$legacy_tfvars")" && pwd)/$(basename "$legacy_tfvars")"

# 0. Preconditions.
tf_version="$(terraform version -json | python3 -c 'import json,sys; print(json.load(sys.stdin)["terraform_version"])')"
python3 - "$tf_version" <<'EOF' || { echo "Terraform $tf_version is too old; 1.11 or newer is required" >&2; exit 1; }
import sys
major, minor = (int(p) for p in sys.argv[1].split(".")[:2])
sys.exit(0 if (major, minor) >= (1, 11) else 1)
EOF

umask 077
work="$(mktemp -d "${TMPDIR:-/tmp}/reducto-migrate-aws.XXXXXX")"
echo "Work directory (mode 0700, holds secrets): $work"

# 1. Back up the state and read its shape. Read-only.
terraform -chdir="$ROOT_DIR" state pull > "$work/before.tfstate"
terraform -chdir="$ROOT_DIR" state list | sort > "$work/before.addresses"
echo "State backed up: $(wc -l < "$work/before.addresses" | tr -d ' ') addresses"
if [[ ! -s "$work/before.addresses" ]]; then
  echo "The state is empty. Point the root at the legacy deployment's state first." >&2
  exit 1
fi

# On exit: remove the temporary import file and the files that hold secrets,
# and after a failure that may have changed real state, repeat how to restore
# it. The state backup in $work stays only while a restore may need it.
real_state_touched=false
import_file=""
restore_from="$work/before.tfstate"
on_exit() {
  local code=$?
  [[ -n "$import_file" ]] && rm -f "$import_file"
  rm -rf "$work/migration.tfplan" "$work/plan.json" "$work/repo"
  if [[ $code -ne 0 ]] && $real_state_touched; then
    print_rollback "$ROOT_DIR" "$restore_from"
  fi
  if ! $real_state_touched || [[ "$restore_from" != "$work/before.tfstate" ]]; then
    rm -f "$work/before.tfstate"
  fi
}
trap on_exit EXIT

# Steps 2-5 always run on a copy of the root and the state first, so a plan that
# fails the check stops the script before anything real changes. Copy the
# whole repository: the root reads ../shared modules and ../../helm values, and
# relative paths in the tfvars (reducto_extra_values_files) must resolve the
# same way as in the real root.
copy="$work/repo"
mkdir -p "$copy"
tar -cf - --exclude='.git' --exclude='.terraform' --exclude='*.tfstate*' \
  --exclude='*.tfplan' --exclude='migration.auto.tfvars' . | tar -xf - -C "$copy"
cp "$work/before.tfstate" "$copy/$ROOT_DIR/dry-run.tfstate"
cat > "$copy/$ROOT_DIR/zz_migrate_dry_run_override.tf" <<'EOF'
terraform {
  backend "local" {
    path = "dry-run.tfstate"
  }
}
EOF
terraform -chdir="$copy/$ROOT_DIR" init -input=false -reconfigure > "$work/init.log"

tf() { terraform -chdir="$run_dir" "$@"; }

# Stops the script after a failed plan or check, saying what has changed.
check_failed() { # message
  echo "$1 Plan log: $work/plan.log" >&2
  if $real_state_touched; then
    echo "Nothing was applied, but the kubectl provider in the real state was already swapped." >&2
  else
    echo "Nothing was changed." >&2
  fi
  exit 1
}

# Steps 2-5 in $run_dir. $real says whether that's the real root and state.
# Don't call it from an if or ||: that turns off set -e inside it.
prepare_and_check() {
  # 2. Swap the kubectl provider. This only rewrites provider references in state.
  if grep -q "gavinbunney/kubectl" "$work/before.tfstate"; then
    echo "State uses $LEGACY_KUBECTL; terraform/aws uses $NEW_KUBECTL."
    if $real; then
      confirm_typed "Next: rewrite the kubectl provider in the real state." \
        "terraform -chdir=$ROOT_DIR state replace-provider $LEGACY_KUBECTL $NEW_KUBECTL"
      real_state_touched=true
      # -auto-approve: the typed "yes" above is the confirmation. Terraform's own
      # prompt exits 0 on "no", so the script couldn't tell it was declined.
      tf state replace-provider -auto-approve -lock-timeout=5m "$LEGACY_KUBECTL" "$NEW_KUBECTL"
    else
      # A throwaway copy of the state, so no confirmation.
      tf state replace-provider -auto-approve -lock-timeout=5m "$LEGACY_KUBECTL" "$NEW_KUBECTL" > /dev/null
    fi
  fi

  # 3. Inputs that keep the legacy shape.
  python3 - "$work/before.tfstate" "$run_dir/migration.auto.tfvars" <<'EOF'
import json, sys

state = json.load(open(sys.argv[1]))
addresses, attrs = set(), {}
for r in state.get("resources", []):
    if r.get("mode") != "managed":
        continue
    base = (r["module"] + "." if r.get("module") else "") + f'{r["type"]}.{r["name"]}'
    for inst in r.get("instances", []):
        key = inst.get("index_key")
        addr = base if key is None else f"{base}[{json.dumps(key)}]"
        addresses.add(addr)
        attrs[addr] = inst.get("attributes", {})

# Each add-on by its legacy address and its terraform/aws address, so a re-run
# after a partial apply (when migrations.tf has already moved them) still finds it.
def has(*names):
    return any(n in addresses for n in names)

lines = [
    "# Written by scripts/migrate/aws.sh from the legacy state. Keep these values",
    "# until the migration is verified; change them later as separate reviewed plans.",
    '# The legacy root named the RDS Proxy security group "rds_proxy".',
    'rds_proxy_security_group_name = "rds_proxy"',
    f"enable_reducto                = {str(has('helm_release.reducto[0]', 'module.reducto[0].helm_release.reducto')).lower()}",
    f"enable_ingress_nginx          = {str(has('helm_release.ingress_nginx', 'helm_release.ingress_nginx[0]')).lower()}",
    f"enable_cert_manager           = {str(has('helm_release.cert_manager', 'helm_release.cert_manager[0]')).lower()}",
    f"enable_prometheus             = {str(has('helm_release.kube_prometheus_stack', 'helm_release.kube_prometheus_stack[0]')).lower()}",
    f"enable_otel_collector         = {str(has('helm_release.opentelemetry_collector[0]')).lower()}",
    f"enable_elasticache            = {str(has('aws_elasticache_replication_group.reducto[0]')).lower()}",
    f"enable_nvidia_device_plugin   = {str(has('helm_release.nvidia_device_plugin[0]')).lower()}",
    f"enable_vllm_stack             = {str(has('helm_release.vllm_stack[0]')).lower()}",
]

cluster = attrs.get("module.eks.aws_eks_cluster.this[0]", {})
vpc = (cluster.get("vpc_config") or [{}])[0]
if "endpoint_public_access" in vpc:
    lines.append("# Live EKS API access; make it private later as a separate change.")
    lines.append(f"cluster_endpoint_public_access       = {str(vpc['endpoint_public_access']).lower()}")
    lines.append(f"cluster_endpoint_public_access_cidrs = {json.dumps(sorted(vpc.get('public_access_cidrs') or []))}")

node_group = attrs.get('module.eks.module.eks_managed_node_group["system"].aws_eks_node_group.this[0]', {})
if node_group.get("release_version"):
    lines.append("# The running system node AMI release; roll nodes later in a separate plan.")
    lines.append(f'system_node_ami_release_version = {json.dumps(node_group["release_version"])}')

release = attrs.get("helm_release.reducto[0]") or attrs.get("module.reducto[0].helm_release.reducto", {})
if release.get("version"):
    lines.append("# The chart the legacy release runs; upgrade it in a later plan.")
    lines.append(f'reducto_helm_chart_version = "{release["version"]}"')

open(sys.argv[2], "w").write("\n".join(lines) + "\n")
EOF
  tf fmt migration.auto.tfvars > /dev/null
  echo "Wrote $run_dir/migration.auto.tfvars:"
  sed 's/^/  /' "$run_dir/migration.auto.tfvars"
  if $real; then check_not_committable "$run_dir/migration.auto.tfvars"; fi
  if grep -qE '^(helm_release.datadog|module.addon_datadog.helm_release.datadog)\[0\]$' "$work/before.addresses"; then
    echo "Datadog is in state: the legacy tfvars must still set datadog_api_key, or the plan deletes it."
  fi

  # 4. The namespace import, for this plan and apply only.
  if grep -qE '^(helm_release.reducto\[0\]|module.reducto\[0\].helm_release.reducto)$' "$work/before.addresses" \
    && ! grep -q 'kubectl_manifest.namespace$' "$work/before.addresses"; then
    import_file="$run_dir/migration_import.tf"
    cat > "$import_file" <<'EOF'
# Temporary, written by scripts/migrate/aws.sh and removed when it exits.
import {
  to = module.reducto[0].kubectl_manifest.namespace
  id = "v1//Namespace//reducto"
}
EOF
  fi

  # 5. Plan and check. migration.auto.tfvars loads automatically; the legacy
  # tfvars are given explicitly, so values the customer set win over it.
  tf plan -input=false -lock-timeout=5m -var-file="$legacy_tfvars" \
    -out="$work/migration.tfplan" > "$work/plan.log" 2>&1 || check_failed "The plan failed."
  tf show -json "$work/migration.tfplan" > "$work/plan.json"
  python3 "$ASSERT" "$work/plan.json" --allow-creates "$ALLOW_CREATES" ||
    check_failed "The plan failed the migration check."
  rm -f "$work/plan.json"
}

echo "Dry run: working on a copy in $copy. The real state isn't changed."
run_dir="$copy/$ROOT_DIR"
real=false
prepare_and_check
rm -f "$work/migration.tfplan" "$copy/$ROOT_DIR/dry-run.tfstate"*
echo
if ! $apply; then
  echo "Dry run passed. Nothing changed."
  echo "With --apply, the script would run these on the real state, each after a typed 'yes':"
  grep -q "gavinbunney/kubectl" "$work/before.tfstate" &&
    echo "  terraform -chdir=$ROOT_DIR state replace-provider $LEGACY_KUBECTL $NEW_KUBECTL"
  echo "  terraform -chdir=$ROOT_DIR apply <the checked plan>"
  exit 0
fi

echo "The copy's plan passed the check. Now the same steps on the real root and state."
started="$(migration_started "$ROOT_DIR" "$work/before.tfstate")"
grep -q "alekc/kubectl" "$work/before.tfstate" && started=yes
restore_from="$(restore_point aws "$work/before.tfstate" "$started" "the state bucket's object versioning")"
print_rollback "$ROOT_DIR" "$restore_from"
run_dir="$ROOT_DIR"
real=true
prepare_and_check
confirm_typed "Next: apply the checked plan. Review the updates listed above first." \
  "terraform -chdir=$ROOT_DIR apply $work/migration.tfplan"
real_state_touched=true
tf apply -input=false -lock-timeout=5m "$work/migration.tfplan"
rm -f "$work/migration.tfplan" # holds secrets; the state backup stays for the rollback
echo "Applied. Next: terraform -chdir=$ROOT_DIR plan -detailed-exitcode -var-file=\"$legacy_tfvars\" should exit 0."
print_rollback "$ROOT_DIR" "$restore_from"
