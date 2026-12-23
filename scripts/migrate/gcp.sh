#!/usr/bin/env bash
# Adopts a deployment made by the legacy reducto-onprem-gcp root into
# terraform/gcp, as far as Terraform's own blocks can't: see migrations.tf for
# the address moves and for forgetting the legacy password generator.
#
# Run it from the repository root after `terraform -chdir=terraform/gcp init`
# points at the legacy deployment's state (the same backend, or a copy of it
# for a rehearsal). It:
#
#   1. backs up the state into a mode-0700 work directory
#   2. writes migration.auto.tfvars (mode 0600, it holds the database
#      password) with the inputs that keep the legacy shape: the current Cloud
#      SQL password as database_password, so migrations.tf can forget the
#      legacy generator without rotating the password; the running GKE
#      version; the Memorystore settings; the legacy add-on shape; and the
#      chart version
#   3. saves a plan with the legacy tfvars and checks it with
#      scripts/migrate/assert_plan.py
#
# Steps 2-3 always run first on a copy of the root and the state in the work
# directory, so the real state and terraform/gcp aren't changed; without
# --apply, that's all it does (a dry run). With --apply, once the copy's plan
# passes the check, steps 2-3 run again on the real root, and only that checked
# plan is applied, after the script prints the exact command and waits for a
# typed "yes"; there's no flag to skip that.
#
# With --apply it also keeps a backup of the state from before the migration
# in ~/.local/state/reducto-migrate (or $REDUCTO_MIGRATE_BACKUP_DIR) and prints
# the command that restores it. If a run stops partway, run the same command
# again: the moves are idempotent, the database password is read from the
# Cloud SQL user in state, and the restore command still points at the backup
# from before the first run.
#
# Usage:
#   scripts/migrate/gcp.sh --legacy-tfvars PATH [--apply]

set -euo pipefail
source "$(dirname "$0")/lib.sh"

ROOT_DIR="terraform/gcp"
ASSERT="scripts/migrate/assert_plan.py"
ALLOW_CREATES="tests/migration/expected-creates/gcp.txt"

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

# 0. Preconditions. migrations.tf uses a removed block, which needs 1.7.
tf_version="$(terraform version -json | python3 -c 'import json,sys; print(json.load(sys.stdin)["terraform_version"])')"
python3 - "$tf_version" <<'EOF' || { echo "Terraform $tf_version is too old; 1.7 or newer is required" >&2; exit 1; }
import sys
major, minor = (int(p) for p in sys.argv[1].split(".")[:2])
sys.exit(0 if (major, minor) >= (1, 7) else 1)
EOF

umask 077
work="$(mktemp -d "${TMPDIR:-/tmp}/reducto-migrate-gcp.XXXXXX")"
echo "Work directory (mode 0700, holds secrets): $work"

# 1. Back up the state and read its shape. Read-only.
terraform -chdir="$ROOT_DIR" state pull > "$work/before.tfstate"
terraform -chdir="$ROOT_DIR" state list | sort > "$work/before.addresses"
echo "State backed up: $(wc -l < "$work/before.addresses" | tr -d ' ') addresses"
if [[ ! -s "$work/before.addresses" ]]; then
  echo "The state is empty. Point the root at the legacy deployment's state first." >&2
  exit 1
fi

real_state_touched=false
restore_from="$work/before.tfstate"
# On exit: remove the files that hold secrets, and after a failure that may
# have changed real state, repeat how to restore it. The state backup in $work
# stays only while a restore may need it.
on_exit() {
  local code=$?
  rm -rf "$work/migration.tfplan" "$work/plan.json" "$work/repo"
  if [[ $code -ne 0 ]] && $real_state_touched; then
    print_rollback "$ROOT_DIR" "$restore_from"
  fi
  if ! $real_state_touched || [[ "$restore_from" != "$work/before.tfstate" ]]; then
    rm -f "$work/before.tfstate"
  fi
}
trap on_exit EXIT

# Steps 2-3 always run on a copy of the root and the state first, so a plan that
# fails the check stops the script before anything real is written. Copy the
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

# Steps 2-3 in $run_dir. $real says whether that's the real root.
# Don't call it from an if or ||: that turns off set -e inside it.
prepare_and_check() {
  # 2. Inputs that keep the legacy shape.
  python3 - "$work/before.tfstate" "$run_dir/migration.auto.tfvars" "$ROOT_DIR/migration.auto.tfvars" <<'EOF'
import json, os, re, sys, tempfile

state = json.load(open(sys.argv[1]))
attrs = {}
for r in state.get("resources", []):
    if r.get("mode") != "managed":
        continue
    base = (r["module"] + "." if r.get("module") else "") + f'{r["type"]}.{r["name"]}'
    for inst in r.get("instances", []):
        key = inst.get("index_key")
        attrs[base if key is None else f"{base}[{json.dumps(key)}]"] = inst.get("attributes", {})

# A tfvars string is a template: a literal ${ or %{ must be written $${ or %%{.
def escape(v):
    return json.dumps(v).replace("${", "$${").replace("%{", "%%{")

def unescape(v):
    return v.replace("$${", "${").replace("%%{", "%{")

def first(prefix):
    for addr, a in attrs.items():
        if addr == prefix or addr.startswith(prefix + "["):
            return a
    return {}

# Read each value from its legacy or its terraform/gcp address, so a re-run
# after a partial apply (when migrations.tf has already moved or forgotten
# them) still finds it.
# The password: the legacy generator's value, or once migrations.tf has
# forgotten the generator, the one the Cloud SQL user has in state (the same
# address in both roots).
generated = first("random_string.db_password").get("result")
in_state = generated or first("module.pg.google_sql_user.default").get("password")
written = None
if os.path.exists(sys.argv[3]):
    m = re.search(r'^database_password\s*=\s*(".*")\s*$', open(sys.argv[3]).read(), re.M)
    written = unescape(json.loads(m.group(1))) if m else None
if written and in_state and written != in_state:
    sys.exit(
        f"{sys.argv[3]} sets a database_password that isn't the one in state, so the plan\n"
        "would change the Cloud SQL user's password. Is it from another deployment?\n"
        "Move it aside and run this again: the password is read from state."
    )
password = in_state or written
if not password:
    print("WARNING: no database password in state or in migration.auto.tfvars; the plan "
          "will create a new one, and the check stops it.", file=sys.stderr)
cluster = first("module.gke.google_container_cluster.primary")
redis = first("google_redis_instance.reducto")
release = attrs.get("helm_release.reducto") or attrs.get("module.reducto.helm_release.reducto", {})

lines = [
    "# Written by scripts/migrate/gcp.sh from the legacy state. It holds the",
    "# database password: keep it mode 0600 and out of git, and move the value",
    "# to your secret store. Keep the other values until the migration is",
    "# verified; change them later as separate reviewed plans.",
]
if password:
    lines.append(f"database_password = {escape(password)}")
if cluster.get("master_version"):
    lines.append("# The running GKE version.")
    lines.append(f'kubernetes_version = "{cluster["master_version"]}"')
lines += [
    "# Legacy ran GCE ingress and no cert-manager or Prometheus.",
    "enable_ingress_nginx = false",
    "enable_cert_manager = false",
    "enable_prometheus = false",
    f"enable_managed_redis = {str(bool(redis)).lower()}",
]
if redis:
    consumed = bool(first("kubectl_manifest.redis_ca") or first("module.reducto.kubectl_manifest.redis_ca"))
    lines.append(f'managed_redis_tier = "{redis.get("tier")}"')
    lines.append(f"managed_redis_memory_size_gb = {redis.get('memory_size_gb')}")
    lines.append(f'managed_redis_version = "{redis.get("redis_version")}"')
    lines.append(f"mount_managed_redis_ca = {str(consumed).lower()}")
if release.get("version"):
    lines.append("# The chart the legacy release runs; upgrade it in a later plan.")
    lines.append(f'reducto_helm_chart_version = "{release["version"]}"')

# It holds the password: write a new 0600 file and rename it over the old one,
# since writing to an existing file keeps that file's mode.
# The .tfvars suffix keeps a leftover temp file gitignored.
fd, tmp = tempfile.mkstemp(dir=os.path.dirname(os.path.abspath(sys.argv[2])), prefix=".migration-tmp-", suffix=".tfvars")
try:
    with os.fdopen(fd, "w") as f:
        f.write("\n".join(lines) + "\n")
    os.replace(tmp, sys.argv[2])
except BaseException:
    os.unlink(tmp)
    raise
EOF
  tf fmt migration.auto.tfvars > /dev/null
  echo "Wrote $run_dir/migration.auto.tfvars (database_password not shown):"
  grep -v '^database_password' "$run_dir/migration.auto.tfvars" | sed 's/^/  /'
  echo "It holds the database password: keep it mode 0600 and out of git."
  if $real; then check_not_committable "$run_dir/migration.auto.tfvars"; fi
  if grep -qE '^(helm_release.datadog|module.addon_datadog.helm_release.datadog)(\[0\])?$' "$work/before.addresses"; then
    echo "Datadog is in state: the legacy tfvars must still set datadog_api_key, or the plan deletes it."
  fi

  # 3. Plan and check. migration.auto.tfvars loads automatically; the legacy
  # tfvars are given explicitly, so values the customer set win over it.
  tf plan -input=false -lock-timeout=5m -var-file="$legacy_tfvars" \
    -out="$work/migration.tfplan" > "$work/plan.log" 2>&1 || check_failed "The plan failed."
  tf show -json "$work/migration.tfplan" > "$work/plan.json"
  python3 "$ASSERT" "$work/plan.json" --allow-creates "$ALLOW_CREATES" ||
    check_failed "The plan failed the migration check."
  rm -f "$work/plan.json"
}

check_failed() { # message
  echo "$1 Nothing was applied. Plan log: $work/plan.log" >&2
  exit 1
}

echo "Dry run: working on a copy in $copy. The real state isn't changed."
run_dir="$copy/$ROOT_DIR"
real=false
prepare_and_check
rm -f "$work/migration.tfplan" "$copy/$ROOT_DIR/dry-run.tfstate"*
echo
if ! $apply; then
  echo "Dry run passed. Nothing changed. With --apply, the script would run this on"
  echo "the real state after a typed 'yes':"
  echo "  terraform -chdir=$ROOT_DIR apply <the checked plan>"
  exit 0
fi

echo "The copy's plan passed the check. Now the same steps on the real root."
started="$(migration_started "$ROOT_DIR" "$work/before.tfstate")"
restore_from="$(restore_point gcp "$work/before.tfstate" "$started" "the state bucket's object versioning")"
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
