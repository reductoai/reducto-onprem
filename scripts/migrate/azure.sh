#!/usr/bin/env bash
# Adopts a deployment made by the legacy reducto-onprem-azure root into the
# terraform/azure-infrastructure and terraform/azure-platform roots. The
# address renames are in each root's migrations.tf; this script does what
# Terraform's blocks can't:
#
#   1. splits the legacy state offline: the Kubernetes objects, the Reducto
#      release and Private Link go to a platform state, everything else to an
#      infrastructure state, and every legacy resource lands in exactly one
#   2. writes migration.auto.tfvars in each root with the inputs that keep the
#      legacy shape (AKS version, system pool taint, PostgreSQL password length,
#      the load-balancer frontend Private Link uses, chart version) and the
#      migration-only KEDA handoff (AKS's built-in KEDA off, the KEDA Helm
#      release takes over its CRDs)
#   3. writes the infrastructure outputs the platform stage reads (refresh-only)
#   4. adds a temporary migration_import.tf to the platform root that imports
#      the reducto namespace the legacy Helm release created (a static import
#      would fail fresh installs, so it can't live in migrations.tf), and
#      removes it on exit
#   5. saves a plan for each root and checks it with
#      scripts/migrate/assert_plan.py
#   6. removes Reducto's KEDA ScaledObjects while AKS's KEDA operator still runs,
#      so it clears their finalizers; otherwise AKS leaves scaledobjects.keda.sh
#      stuck deleting with no operator to finish it. The Reducto release
#      recreates them under the KEDA Helm release in the platform apply. It
#      stops if any other KEDA object is in the cluster.
#
# By default it's a dry run on a copy of both roots and the split states in a
# mode-0700 work directory; nothing outside it changes. With --apply, the split
# states are pushed to the roots' backends, which must be empty, and the checked
# plans are applied in order: infrastructure, then a wait until AKS has removed
# its built-in KEDA, then a fresh platform plan. Before each change to real
# state the script prints the exact command and waits for a typed "yes";
# there's no flag to skip that. The legacy state is only read, never changed.
#
# If a run stops partway, run the same command again. It recognizes the state an
# earlier run pushed or applied (the same lineage, and only addresses a
# migration can leave), skips the push, and carries on from the plans; a root
# that already matches is not applied again.
#
# Run it from the repository root after `terraform init` in both roots.
#
# Usage:
#   scripts/migrate/azure.sh --legacy-state PATH --legacy-tfvars PATH [--apply]

set -euo pipefail
source "$(dirname "$0")/lib.sh"

INFRA="terraform/azure-infrastructure"
PLATFORM="terraform/azure-platform"
ASSERT="scripts/migrate/assert_plan.py"
ALLOW_DIR="tests/migration/expected-creates"
# Legacy resources that belong to the platform root. Everything else stays in
# the infrastructure state.
PLATFORM_RESOURCES=(
  "kubectl_manifest.nginx-ingress-controller"
  "helm_release.reducto"
  "azurerm_private_link_service.reducto"
)

legacy_state=""
legacy_tfvars=""
apply=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --legacy-state) legacy_state="$2"; shift 2 ;;
    --legacy-tfvars) legacy_tfvars="$2"; shift 2 ;;
    --apply) apply=true; shift ;;
    -h | --help) sed -n '2,44p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
for f in "$legacy_state" "$legacy_tfvars"; do
  [[ -n "$f" && -f "$f" ]] || { echo "--legacy-state and --legacy-tfvars must name existing files" >&2; exit 2; }
done
[[ -f "$INFRA/migrations.tf" && -f "$PLATFORM/migrations.tf" ]] || { echo "run this from the repository root" >&2; exit 2; }
abs() { echo "$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"; }
legacy_state="$(abs "$legacy_state")"
legacy_tfvars="$(abs "$legacy_tfvars")"
for c in terraform python3 az kubectl; do command -v "$c" > /dev/null || { echo "missing $c" >&2; exit 1; }; done

# 0. Preconditions.
tf_version="$(terraform version -json | python3 -c 'import json,sys; print(json.load(sys.stdin)["terraform_version"])')"
python3 - "$tf_version" <<'EOF' || { echo "Terraform $tf_version is too old; 1.7 or newer is required" >&2; exit 1; }
import sys
major, minor = (int(p) for p in sys.argv[1].split(".")[:2])
sys.exit(0 if (major, minor) >= (1, 7) else 1)
EOF

umask 077
work="$(mktemp -d "${TMPDIR:-/tmp}/reducto-migrate-azure.XXXXXX")"
echo "Work directory (mode 0700, holds secrets): $work"
cp "$legacy_state" "$work/legacy.tfstate"

# The legacy state is never changed, so going back means emptying the two new
# roots' states and running the legacy root again. Once the run has touched
# KEDA, that isn't enough: these say how far it got.
keda_drained=false     # Reducto's ScaledObjects were deleted
aks_keda_off=false     # the infrastructure apply turned AKS's built-in KEDA off
platform_applied=false # the KEDA Helm release runs KEDA
legacy_revision=""     # the Reducto release revision the legacy state records
print_azure_rollback() {
  echo
  echo "To go back (state only; it doesn't undo an apply): keep running the legacy root"
  echo "against its unchanged state ($legacy_state), and empty both new roots' states:"
  echo "  terraform -chdir=$INFRA state list | xargs terraform -chdir=$INFRA state rm"
  echo "  terraform -chdir=$PLATFORM state list | xargs terraform -chdir=$PLATFORM state rm"
  if $platform_applied; then
    echo "KEDA now runs from the KEDA Helm release, so going back also means handing it back"
    echo "to AKS: see \"Going back after the KEDA handoff\" in docs/migrate-from-legacy.md."
  elif $keda_drained || $aks_keda_off; then
    $aks_keda_off &&
      echo "The infrastructure apply turns AKS's built-in KEDA off: apply the legacy root to turn it back on."
    echo "Reducto's KEDA ScaledObjects were deleted, and the legacy root doesn't recreate them."
    echo "Once AKS's KEDA runs, redeploy the release's revision to bring them back:"
    echo "  helm rollback $release_name ${legacy_revision:-<current revision>} -n $release_namespace"
  fi
}

# On exit: remove the temporary import file and the files that hold secrets
# (saved plans, state copies and splits, the copied repository; a re-run makes
# them again), and after a failure that may have changed real state, repeat how
# to go back.
real_state_touched=false
import_file=""
on_exit() {
  local code=$?
  [[ -n "$import_file" ]] && rm -f "$import_file"
  rm -rf "$work"/*.tfplan "$work"/*.tfstate* "$work"/*.json "$work/repo" "$work/split" "$work/kubeconfig"
  if [[ $code -ne 0 ]] && $real_state_touched; then
    print_azure_rollback
  fi
}
trap on_exit EXIT

managed_addresses() {
  python3 - "$1" <<'EOF'
import json, sys
state = json.load(open(sys.argv[1]))
for r in state.get("resources", []):
    if r.get("mode") != "managed":
        continue
    base = (r["module"] + "." if r.get("module") else "") + f'{r["type"]}.{r["name"]}'
    for inst in r.get("instances", []):
        key = inst.get("index_key")
        print(base if key is None else f"{base}[{json.dumps(key)}]")
EOF
}

STATE_PY="scripts/migrate/azure_state.py"
NAMESPACE_ADDRESS="module.reducto.kubectl_manifest.namespace"

# Prints what the state in $1 is, compared with the split in $2 for root $3:
# empty, split, migrating (an earlier run's push or apply) or other.
backend_holds() { # current split root label
  python3 "$STATE_PY" backend-holds "$1" "$2" --root "$3" \
    --allow-creates "$ALLOW_DIR/azure-$4.txt" --extra "$NAMESPACE_ADDRESS"
}

# 1. Split the legacy state offline.
cp "$work/legacy.tfstate" "$work/infrastructure.tfstate"
mkdir "$work/split"
for address in "${PLATFORM_RESOURCES[@]}"; do
  if grep -qx -- "$address\(\[.*\]\)\{0,1\}" <(managed_addresses "$work/legacy.tfstate"); then
    (cd "$work/split" && terraform state mv -lock=false -backup=- \
      -state="$work/infrastructure.tfstate" -state-out="$work/platform.tfstate" \
      "$address" "$address" > /dev/null)
  fi
done
managed_addresses "$work/legacy.tfstate" | sort > "$work/legacy.addresses"
managed_addresses "$work/infrastructure.tfstate" | sort > "$work/infrastructure.addresses"
managed_addresses "$work/platform.tfstate" | sort > "$work/platform.addresses"
if ! diff -q <(sort "$work/infrastructure.addresses" "$work/platform.addresses") "$work/legacy.addresses" > /dev/null \
  || [[ -n "$(comm -12 "$work/infrastructure.addresses" "$work/platform.addresses")" ]]; then
  echo "The split lost or duplicated a resource; see $work/*.addresses" >&2
  exit 1
fi
# The platform split gets a lineage derived from the legacy one (the
# infrastructure split keeps the legacy lineage), so a later run knows it.
python3 - "$work/platform.tfstate" "$(python3 "$STATE_PY" platform-lineage "$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["lineage"])' "$work/legacy.tfstate")")" <<'EOF'
import json, sys
s = json.load(open(sys.argv[1]))
s["lineage"] = sys.argv[2]
json.dump(s, open(sys.argv[1], "w"), indent=2)
EOF
echo "Split $(wc -l < "$work/legacy.addresses" | tr -d ' ') legacy resources:" \
  "$(wc -l < "$work/infrastructure.addresses" | tr -d ' ') infrastructure," \
  "$(wc -l < "$work/platform.addresses" | tr -d ' ') platform, each in exactly one state."

# KEDA preflight. The legacy enable_keda turned on AKS's built-in KEDA, which
# the infrastructure apply turns off. AKS removes its operator before the
# ScaledObjects, so one that still has finalizer.keda.sh keeps its CRD stuck
# deleting with no operator to finish it. Reducto's own objects are removed
# while the operator still runs (just before the infrastructure apply); any
# other KEDA object stops the script, in the dry run too. Read-only, so it runs
# before anything is pushed.
legacy_attr() { # address attribute
  python3 - "$work/legacy.tfstate" "$1" "$2" <<'EOF'
import json, sys
for r in json.load(open(sys.argv[1])).get("resources", []):
    if r.get("mode") == "managed" and f'{r["type"]}.{r["name"]}' == sys.argv[2]:
        for inst in r.get("instances", []):
            print(inst.get("attributes", {}).get(sys.argv[3]) or "")
            raise SystemExit
EOF
}
legacy_keda="$(python3 - "$work/legacy.tfstate" <<'EOF'
import json, sys
aks = [i.get("attributes", {}) for r in json.load(open(sys.argv[1])).get("resources", [])
       if r.get("mode") == "managed" and f'{r["type"]}.{r["name"]}' == "azurerm_kubernetes_cluster.main"
       for i in r.get("instances", [])]
print(str(any(p.get("keda_enabled") for a in aks for p in a.get("workload_autoscaler_profile") or [])).lower())
EOF
)"
release_name="$(legacy_attr helm_release.reducto name)"
release_namespace="$(legacy_attr helm_release.reducto namespace)"
release_name="${release_name:-reducto}"
release_namespace="${release_namespace:-reducto}"
legacy_revision="$(python3 - "$work/legacy.tfstate" <<'EOF'
import json, sys
for r in json.load(open(sys.argv[1])).get("resources", []):
    if r.get("mode") == "managed" and f'{r["type"]}.{r["name"]}' == "helm_release.reducto":
        for inst in r.get("instances", []):
            meta = (inst.get("attributes") or {}).get("metadata") or {}
            meta = (meta[0] if meta else {}) if isinstance(meta, list) else meta
            print(meta.get("revision") or "")
            raise SystemExit
EOF
)"
drain=()
keda_read_failed() {
  echo "Couldn't read KEDA's state from the cluster; stopped. $1" >&2
  exit 1
}
# The number of AKS KEDA deployments left in kube-system; fails when kubectl does.
keda_deployments() {
  local out
  out="$(kubectl get deployments -n kube-system -o name)" || return 1
  grep -ci keda <<< "$out" || [[ $? == 1 ]] # 1 is no match; grep still prints 0
}
# One line per KEDA CRD: "<name> deleting|present"; fails when kubectl does.
keda_crds() {
  local out
  out="$(kubectl get crd -o json)" || return 1
  python3 -c '
import json, sys
for c in json.load(sys.stdin)["items"]:
    name = c["metadata"]["name"]
    if name.endswith("keda.sh"):
        print(name, "deleting" if c["metadata"].get("deletionTimestamp") else "present")' <<< "$out"
}
# One line per ScaledObject and ScaledJob (see azure_state.py keda-objects).
keda_objects() {
  local crds kinds=()
  crds="$(keda_crds)" || return 1
  grep -q '^scaledobjects.keda.sh ' <<< "$crds" && kinds+=(scaledobjects.keda.sh)
  grep -q '^scaledjobs.keda.sh ' <<< "$crds" && kinds+=(scaledjobs.keda.sh)
  [[ ${#kinds[@]} -eq 0 ]] && return 0
  kubectl get "$(IFS=,; echo "${kinds[*]}")" --all-namespaces -o json > "$work/keda-objects.json" || return 1
  python3 "$STATE_PY" keda-objects "$work/keda-objects.json" \
    --release "$release_name" --namespace "$release_namespace"
}
if $legacy_keda; then
  export KUBECONFIG="$work/kubeconfig"
  az aks get-credentials --resource-group "$(legacy_attr azurerm_kubernetes_cluster.main resource_group_name)" \
    --name "$(legacy_attr azurerm_kubernetes_cluster.main name)" --file "$KUBECONFIG" --overwrite-existing > /dev/null
  objects="$(keda_objects)" || keda_read_failed "Nothing was changed."
  if grep -q '^other ' <<< "$objects"; then
    echo "These KEDA objects don't belong to the Reducto release ($release_namespace/$release_name):" >&2
    grep '^other ' <<< "$objects" | cut -d' ' -f2- | sed 's/^/  /' >&2
    echo "Turning off AKS's built-in KEDA would leave them stuck deleting. Move them to another" >&2
    echo "autoscaler or delete them, then run this again. Nothing was changed." >&2
    exit 1
  fi
  aks_keda="$(keda_deployments)" || keda_read_failed "Nothing was changed."
  # A re-run after an earlier run's infrastructure apply: AKS's KEDA is off. And
  # after its platform apply: a Helm release outside kube-system owns the CRDs.
  if $apply && [[ "$aks_keda" == 0 ]]; then
    aks_keda_off=true
    owner="$(kubectl get crd scaledobjects.keda.sh \
      -o jsonpath='{.metadata.annotations.meta\.helm\.sh/release-namespace}' 2> /dev/null || true)"
    [[ -n "$owner" && "$owner" != kube-system ]] && platform_applied=true
  fi
  while read -r _ kind ns name status _; do
    [[ -z "$name" ]] && continue
    target="$(kubectl get "$kind.keda.sh" "$name" -n "$ns" -o jsonpath='{.spec.scaleTargetRef.name}' 2>/dev/null || true)"
    replicas="$(kubectl get deployment "$target" -n "$ns" -o jsonpath='{.spec.replicas}' 2>/dev/null || true)"
    echo "Reducto KEDA object: $kind $ns/$name ($status), scales ${target:-?} (now ${replicas:-?} replicas)"
    # One that's already deleting is waited for too: it must be gone before AKS's
    # operator is.
    if [[ "$aks_keda" != 0 ]]; then
      drain+=("$(tr '[:upper:]' '[:lower:]' <<< "$kind").keda.sh/$name")
    fi
  done < <(grep '^reducto ' <<< "$objects" || true)
  if [[ ${#drain[@]} -gt 0 ]]; then
    echo "These are removed just before the infrastructure apply, while AKS's KEDA operator can"
    echo "still clear their finalizers. The scaled Deployments keep their current replicas until"
    echo "the platform apply recreates the objects under the KEDA Helm release."
  fi
fi

# Where to run: a copy (dry run) or the real roots (--apply).
if $apply; then
  infra_dir="$INFRA"
  platform_dir="$PLATFORM"
  # Read both backends before pushing to either. A root can be empty, hold
  # exactly the split this run would push, or hold what an earlier run pushed
  # and applied; the last two skip the push and carry on. Anything else stops.
  pushes=()
  for pair in "$infra_dir:infrastructure" "$platform_dir:platform"; do
    dir="${pair%%:*}"
    label="${pair##*:}"
    split="$work/$label.tfstate"
    if ! terraform -chdir="$dir" state pull > "$work/current.tfstate"; then
      echo "Couldn't read the state of $dir. Run terraform init there and check access to its backend." >&2
      exit 1
    fi
    holds="$(backend_holds "$work/current.tfstate" "$split" "$dir" "$label")"
    rm -f "$work/current.tfstate"
    case "$holds" in
      empty) pushes+=("$dir:$split") ;;
      split)
        echo "$dir already holds its split from an earlier run; not pushing it again."
        real_state_touched=true
        ;;
      migrating)
        echo "$dir holds this migration from an earlier run; carrying on from its plan."
        real_state_touched=true
        ;;
      *)
        echo "$dir already has state that isn't this migration's (another lineage, or" >&2
        echo "resources a migration doesn't leave). --apply needs empty backends for both roots." >&2
        exit 1
        ;;
    esac
  done
  print_azure_rollback
  if [[ ${#pushes[@]} -gt 0 ]]; then
    commands=()
    for p in "${pushes[@]}"; do commands+=("terraform -chdir=${p%%:*} state push -force ${p#*:}"); done
    confirm_typed "Next: write the split states to the roots' empty backends." "${commands[@]}"
    real_state_touched=true
    for p in "${pushes[@]}"; do
      # -force: the backend holds no resources (read above), but after a rollback
      # that emptied it with state rm it keeps its outputs and a newer serial, and
      # a plain push refuses that.
      if ! terraform -chdir="${p%%:*}" state push -force "${p#*:}"; then
        echo "Pushing to ${p%%:*} failed. Fix the cause and run this again: it skips a push that already went through." >&2
        exit 1
      fi
    done
  fi
else
  # Copy the whole repository: the roots read ../shared modules and ../../helm
  # values, and relative paths in the tfvars (reducto_extra_values_files) must
  # resolve the same way as in the real roots.
  copy="$work/repo"
  mkdir -p "$copy"
  tar -cf - --exclude='.git' --exclude='.terraform' --exclude='*.tfstate*' \
    --exclude='*.tfplan' --exclude='migration.auto.tfvars' . | tar -xf - -C "$copy"
  infra_dir="$copy/$INFRA"
  platform_dir="$copy/$PLATFORM"
  for pair in "$infra_dir:infrastructure" "$platform_dir:platform"; do
    dir="${pair%%:*}"
    cp "$work/${pair##*:}.tfstate" "$dir/dry-run.tfstate"
    cat > "$dir/zz_migrate_dry_run_override.tf" <<'EOF'
terraform {
  backend "local" {
    path = "dry-run.tfstate"
  }
}
EOF
    terraform -chdir="$dir" init -input=false -reconfigure > "$work/init-${pair##*:}.log"
  done
  echo "Dry run: working on a copy in $copy. Nothing outside the work directory changes."
fi

# 2. Inputs that keep the legacy shape, plus the migration-only KEDA handoff.
python3 - "$work/legacy.tfstate" "$infra_dir/migration.auto.tfvars" "$platform_dir/migration.auto.tfvars" <<'EOF'
import json, sys

state = json.load(open(sys.argv[1]))
attrs = {}
for r in state.get("resources", []):
    if r.get("mode") != "managed":
        continue
    for inst in r.get("instances", []):
        key = inst.get("index_key")
        addr = f'{r["type"]}.{r["name"]}' + ("" if key is None else f"[{json.dumps(key)}]")
        attrs[addr] = inst.get("attributes", {})

aks = attrs.get("azurerm_kubernetes_cluster.main", {})
pool = (aks.get("default_node_pool") or [{}])[0]
keda = any(p.get("keda_enabled") for p in aks.get("workload_autoscaler_profile") or [])
password = attrs.get("random_password.administrator_password", {})
infra = [
    "# Written by scripts/migrate/azure.sh from the legacy state.",
    f'kubernetes_version                     = "{aks.get("kubernetes_version") or aks.get("current_kubernetes_version")}"',
    f"default_node_pool_only_critical_addons = {str(bool(pool.get('only_critical_addons_enabled'))).lower()}",
    f"postgres_password_length               = {password.get('length', 16)}",
    "# Keep locks off during migration so Contributor can run it; turn on later with Owner.",
    "protect_data_resources                 = false",
]
access = (aks.get("api_server_access_profile") or [{}])[0]
if access:
    # The root always authorizes the VNet itself; carry over the rest, or the
    # plan narrows API access and can lock out this script's own Kubernetes calls.
    vnet = set(attrs.get("azurerm_virtual_network.main", {}).get("address_space") or [])
    cidrs = sorted(set(access.get("authorized_ip_ranges") or []) - vnet)
    infra.append("# Live AKS API access; narrow it later as a separate change.")
    infra.append(f"cluster_endpoint_public_access_cidrs = {json.dumps(cidrs)}")
if keda:
    infra.append("# AKS removes its built-in KEDA so the KEDA Helm release can take over. Keep it:")
    infra.append("# AKS keeps reporting the disabled profile, so removing it plans a change.")
    infra.append("aks_builtin_keda_enabled = false")
open(sys.argv[2], "w").write("\n".join(infra) + "\n")

link = attrs.get("azurerm_private_link_service.reducto", {})
release = attrs.get("helm_release.reducto", {})
platform = [
    "# Written by scripts/migrate/azure.sh from the legacy state.",
    f"enable_private_link_service = {str(bool(link)).lower()}",
    "# Legacy didn't run Prometheus; add it later as its own plan.",
    "enable_prometheus = false",
]
frontends = link.get("load_balancer_frontend_ip_configuration_ids") or []
if frontends:
    platform.append("# Migration only: the frontend the adopted Private Link Service already uses.")
    platform.append(f'internal_load_balancer_frontend_id = "{frontends[0]}"')
if keda:
    platform.append("# Migration only: the KEDA release adopts the CRDs AKS's built-in KEDA leaves behind.")
    platform.append("keda_take_ownership = true")
if release.get("version"):
    platform.append("# The chart the legacy release runs; upgrade it in a later plan.")
    platform.append(f'reducto_helm_chart_version = "{release["version"]}"')
if release.get("chart"):
    platform.append(f'reducto_helm_chart_oci = "{release["chart"]}"')
open(sys.argv[3], "w").write("\n".join(platform) + "\n")
EOF
for dir in "$infra_dir" "$platform_dir"; do
  terraform -chdir="$dir" fmt migration.auto.tfvars > /dev/null
  echo "Wrote $dir/migration.auto.tfvars:"
  sed 's/^/  /' "$dir/migration.auto.tfvars"
  $apply && check_not_committable "$dir/migration.auto.tfvars"
done

check_plan() { # dir label
  terraform -chdir="$1" show -json "$work/$2.tfplan" > "$work/$2.json"
  if ! python3 "$ASSERT" "$work/$2.json" --allow-creates "$ALLOW_DIR/$2.txt"; then
    echo "The $2 plan failed the migration check. Nothing more was applied. Log: $work/$2.log" >&2
    exit 1
  fi
  rm -f "$work/$2.json"
}

handoff() { # infra dir -> platform handoff file
  terraform -chdir="$1" output -json platform_config > "$work/platform-config.json"
  terraform -chdir="$1" output -json platform_secrets > "$work/platform-secrets.json"
  python3 - "$work" <<'EOF'
import json, sys
w = sys.argv[1]
json.dump({
    "infrastructure": json.load(open(f"{w}/platform-config.json")),
    "infrastructure_secrets": json.load(open(f"{w}/platform-secrets.json")),
}, open(f"{w}/platform.auto.tfvars.json", "w"))
EOF
  rm -f "$work/platform-config.json" "$work/platform-secrets.json"
}

# 3. The infrastructure outputs don't exist in legacy state; a refresh-only
# apply writes them without changing anything in Azure.
terraform -chdir="$infra_dir" plan -refresh-only -input=false -lock-timeout=5m \
  -var-file="$legacy_tfvars" -out="$work/infrastructure-refresh.tfplan" > "$work/infrastructure-refresh.log"
if $apply; then
  confirm_typed "Next: apply migrations.tf's moves and write the infrastructure outputs (refresh-only; nothing in Azure changes)." \
    "terraform -chdir=$infra_dir apply $work/infrastructure-refresh.tfplan"
fi
terraform -chdir="$infra_dir" apply -input=false -lock-timeout=5m "$work/infrastructure-refresh.tfplan" >> "$work/infrastructure-refresh.log"
rm -f "$work/infrastructure-refresh.tfplan" # saved plans hold secrets
# The refresh-only apply already carries out migrations.tf's moves, so the
# plan below lists none. Show them here instead.
terraform -chdir="$infra_dir" state list | sort > "$work/infrastructure-after-refresh.addresses"
echo "Infrastructure addresses migrations.tf renamed:"
comm -23 "$work/infrastructure.addresses" "$work/infrastructure-after-refresh.addresses" | sed 's/^/  from /'
comm -13 "$work/infrastructure.addresses" "$work/infrastructure-after-refresh.addresses" | sed 's/^/  to   /'

# 4. The namespace import, for this plan and apply only.
if grep -qx 'helm_release.reducto' "$work/platform.addresses" \
  && ! grep -q 'kubectl_manifest.namespace$' "$work/platform.addresses" \
  && ! terraform -chdir="$platform_dir" state list 2> /dev/null | grep -qx "$NAMESPACE_ADDRESS"; then
  import_file="$platform_dir/migration_import.tf"
  cat > "$import_file" <<'EOF'
# Temporary, written by scripts/migrate/azure.sh and removed when it exits.
import {
  to = module.reducto.kubectl_manifest.namespace
  id = "v1//Namespace//reducto"
}
EOF
fi

# 5. Plan and check each root.
# Saves a plan and sets plan_changes; a re-run finds a root that already matches.
plan_root() { # dir label plan-args...
  local dir=$1 label=$2 rc=0
  shift 2
  terraform -chdir="$dir" plan -input=false -lock-timeout=5m -detailed-exitcode "$@" \
    -out="$work/$label.tfplan" > "$work/$label.log" || rc=$?
  if [[ $rc == 1 ]]; then
    echo "The $label plan failed. Log: $work/$label.log" >&2
    exit 1
  fi
  plan_changes=false
  [[ $rc == 2 ]] && plan_changes=true
  check_plan "$dir" "$label"
}

plan_root "$infra_dir" azure-infrastructure -var-file="$legacy_tfvars"
infra_changes=$plan_changes

plan_platform() {
  handoff "$infra_dir"
  plan_root "$platform_dir" azure-platform -var-file="$legacy_tfvars" -var-file="$work/platform.auto.tfvars.json"
}

if ! $apply; then
  plan_platform
  rm -f "$work/platform.auto.tfvars.json" "$work"/azure-*.tfplan \
    "$infra_dir"/dry-run.tfstate* "$platform_dir"/dry-run.tfstate*
  echo
  echo "Dry run passed. Nothing changed. With --apply, the script would run these,"
  echo "each step after a typed 'yes':"
  echo "  terraform -chdir=$INFRA state push <the infrastructure split>"
  echo "  terraform -chdir=$PLATFORM state push <the platform split>"
  echo "  terraform -chdir=$INFRA apply <a refresh-only plan>"
  [[ ${#drain[@]} -gt 0 ]] && echo "  kubectl delete --namespace $release_namespace ${drain[*]}"
  echo "  terraform -chdir=$INFRA apply <the checked plan>"
  echo "  terraform -chdir=$PLATFORM apply <a fresh checked plan, after the KEDA wait>"
  exit 0
fi

commands=()
[[ ${#drain[@]} -gt 0 ]] && commands+=("kubectl delete --namespace $release_namespace ${drain[*]} --ignore-not-found --wait --timeout=5m")
$infra_changes && commands+=("terraform -chdir=$infra_dir apply $work/azure-infrastructure.tfplan")
if [[ ${#commands[@]} -gt 0 ]]; then
  confirm_typed "Next: apply the checked infrastructure plan. Review the updates listed above first." "${commands[@]}"
  if [[ ${#drain[@]} -gt 0 ]]; then
    keda_drained=true
    kubectl delete --namespace "$release_namespace" "${drain[@]}" --ignore-not-found --wait --timeout=5m
    left="$(keda_objects)" || keda_read_failed "Reducto's KEDA objects may be partly removed; run this again."
    if grep -q '^reducto ' <<< "$left"; then
      echo "Reducto's KEDA objects are still there; stopped before the infrastructure apply:" >&2
      grep '^reducto ' <<< "$left" | cut -d' ' -f2- | sed 's/^/  /' >&2
      echo "Run this again once they're gone. The platform apply recreates them." >&2
      exit 1
    fi
  fi
  if $infra_changes; then
    # Set before the apply: the cluster update can turn AKS's KEDA off and the
    # apply still fail later (on the locks, say).
    $legacy_keda && aks_keda_off=true
    terraform -chdir="$infra_dir" apply -input=false -lock-timeout=5m "$work/azure-infrastructure.tfplan"
  fi
else
  echo "The infrastructure root already matches its plan; nothing to apply."
fi
rm -f "$work/azure-infrastructure.tfplan"

# KEDA settle gate: AKS removes its built-in KEDA asynchronously. A platform
# apply that starts while it's still deleting CRDs can fail.
if grep -q "aks_builtin_keda_enabled" "$infra_dir/migration.auto.tfvars"; then
  echo "Waiting for AKS to remove its built-in KEDA (up to 20 minutes)..."
  # Settled: no KEDA deployment left in kube-system, no KEDA CRD being deleted,
  # and the set of KEDA CRDs unchanged for a minute. A CRD that's still being
  # deleted can vanish after Helm has started adopting it.
  # Both reads fail when kubectl fails, so an unreadable cluster never looks
  # settled.
  read_failed() {
    echo "Couldn't read KEDA's state from the cluster; stopped before the platform apply." >&2
    echo "The infrastructure apply is done. See \"Complete platform state adoption\" in docs/migrate-from-legacy.md." >&2
    exit 1
  }
  settled=false
  for _ in $(seq 1 20); do
    deployments="$(keda_deployments)" || read_failed
    before="$(keda_crds)" || read_failed
    sleep 60
    if [[ "$deployments" == 0 ]] && ! grep -q deleting <<< "$before"; then
      # Check both again: the set of KEDA CRDs must not change over the minute.
      deployments="$(keda_deployments)" || read_failed
      after="$(keda_crds)" || read_failed
      if [[ "$deployments" == 0 && "$after" == "$before" ]]; then settled=true; break; fi
    fi
  done
  if ! $settled; then
    echo "AKS's KEDA hasn't settled:" >&2
    sed 's/^/  /' <<< "$before" >&2
    stuck="$(keda_objects 2> /dev/null | awk '$5 == "deleting" && $6 ~ /finalizer.keda.sh/' || true)"
    if [[ -n "$stuck" ]]; then
      echo "These KEDA objects are stuck deleting on finalizer.keda.sh, with no operator to clear it:" >&2
      cut -d' ' -f2- <<< "$stuck" | sed 's/^/  /' >&2
      echo "Check that each scaled Deployment has enough replicas, clear the finalizer on each" >&2
      echo "object, and run this again:" >&2
      while read -r _ kind ns name _; do
        echo "  kubectl patch $(tr '[:upper:]' '[:lower:]' <<< "$kind").keda.sh $name --namespace $ns --type=merge --patch '{\"metadata\":{\"finalizers\":[]}}'" >&2
      done <<< "$stuck"
    fi
    echo "See \"Complete platform state adoption\" in docs/migrate-from-legacy.md." >&2
    exit 1
  fi
  echo "AKS's built-in KEDA is gone; the CRDs left behind: $(grep -c . <<< "$after" || true)."
fi

plan_platform
if $plan_changes; then
  confirm_typed "Next: apply the checked platform plan. Review the updates listed above first." \
    "terraform -chdir=$platform_dir apply $work/azure-platform.tfplan"
  platform_applied=true
  terraform -chdir="$platform_dir" apply -input=false -lock-timeout=5m \
    "$work/azure-platform.tfplan"
else
  echo "The platform root already matches its plan; nothing to apply."
  platform_applied=true
fi
rm -f "$work/platform.auto.tfvars.json" "$work/azure-platform.tfplan"
print_azure_rollback
cat <<EOF
Applied. Next, once every Reducto ScaledObject is Ready:
  - delete keda_take_ownership from $platform_dir/migration.auto.tfvars
  - plan and apply the platform root: the only change is that flag on the KEDA release
  - keep aks_builtin_keda_enabled = false in $infra_dir/migration.auto.tfvars
  - both roots should then plan with no changes (scripts/azure-stack.sh plan)
EOF
