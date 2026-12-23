#!/usr/bin/env bash

set -Eeuo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
CALLER_DIR=$PWD
INFRA_DIR="$ROOT_DIR/terraform/azure-infrastructure"
PLATFORM_DIR="$ROOT_DIR/terraform/azure-platform"
TMP_DIR=""

cleanup() {
  if [[ -n "$TMP_DIR" && -d "$TMP_DIR" ]]; then
    rm -rf "$TMP_DIR"
  fi
}
trap cleanup EXIT INT TERM

usage() {
  cat <<'EOF'
Usage: scripts/azure-stack.sh <init|plan|apply|destroy|status>

Environment:
  AZURE_INFRA_VAR_FILE          Required for plan, apply, and destroy.
  AZURE_PLATFORM_VAR_FILE       Optional platform-stage tfvars file.
  AZURE_INFRA_BACKEND_CONFIG    Optional infrastructure backend config file.
  AZURE_PLATFORM_BACKEND_CONFIG Optional platform backend config file.
  AZURE_ALLOW_DATA_DESTROY      Must be exactly true before destroy is allowed.
EOF
}

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

require_commands() {
  local command_name
  for command_name in "$@"; do
    command -v "$command_name" >/dev/null 2>&1 || die "required command not found: $command_name"
  done
}

absolute_file() {
  local path=$1
  [[ -n "$path" ]] || die "empty file path"
  if [[ "$path" != /* ]]; then
    path="$CALLER_DIR/$path"
  fi
  [[ -f "$path" ]] || die "file not found: $path"
  (cd "$(dirname "$path")" && printf '%s/%s\n' "$PWD" "$(basename "$path")")
}

prepare_inputs() {
  local require_infra_vars=${1:-false}

  INFRA_VAR_ARGS=()
  PLATFORM_VAR_ARGS=()
  INFRA_INIT_ARGS=(-input=false)
  PLATFORM_INIT_ARGS=(-input=false)

  if [[ "$require_infra_vars" == true ]]; then
    [[ -n "${AZURE_INFRA_VAR_FILE:-}" ]] || die "AZURE_INFRA_VAR_FILE is required"
  fi
  if [[ -n "${AZURE_INFRA_VAR_FILE:-}" ]]; then
    AZURE_INFRA_VAR_FILE=$(absolute_file "$AZURE_INFRA_VAR_FILE")
    INFRA_VAR_ARGS+=("-var-file=$AZURE_INFRA_VAR_FILE")
  fi
  if [[ -n "${AZURE_PLATFORM_VAR_FILE:-}" ]]; then
    AZURE_PLATFORM_VAR_FILE=$(absolute_file "$AZURE_PLATFORM_VAR_FILE")
    PLATFORM_VAR_ARGS+=("-var-file=$AZURE_PLATFORM_VAR_FILE")
  fi
  if [[ -n "${AZURE_INFRA_BACKEND_CONFIG:-}" ]]; then
    AZURE_INFRA_BACKEND_CONFIG=$(absolute_file "$AZURE_INFRA_BACKEND_CONFIG")
    INFRA_INIT_ARGS+=("-backend-config=$AZURE_INFRA_BACKEND_CONFIG")
  fi
  if [[ -n "${AZURE_PLATFORM_BACKEND_CONFIG:-}" ]]; then
    AZURE_PLATFORM_BACKEND_CONFIG=$(absolute_file "$AZURE_PLATFORM_BACKEND_CONFIG")
    PLATFORM_INIT_ARGS+=("-backend-config=$AZURE_PLATFORM_BACKEND_CONFIG")
  fi
}

init_roots() {
  terraform -chdir="$INFRA_DIR" init "${INFRA_INIT_ARGS[@]}"
  terraform -chdir="$PLATFORM_DIR" init "${PLATFORM_INIT_ARGS[@]}"
}

make_temp_dir() {
  if [[ -z "$TMP_DIR" ]]; then
    umask 077
    TMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/reducto-azure-stack.XXXXXX")
    chmod 700 "$TMP_DIR"
  fi
}

infra_outputs_exist() {
  terraform -chdir="$INFRA_DIR" output -json platform_config >/dev/null 2>&1 &&
    terraform -chdir="$INFRA_DIR" output -json platform_secrets >/dev/null 2>&1
}

create_platform_handoff() {
  local config_file secrets_file handoff_file
  make_temp_dir
  config_file="$TMP_DIR/platform-config.json"
  secrets_file="$TMP_DIR/platform-secrets.json"
  handoff_file="$TMP_DIR/platform.auto.tfvars.json"

  terraform -chdir="$INFRA_DIR" output -json platform_config >"$config_file"
  terraform -chdir="$INFRA_DIR" output -json platform_secrets >"$secrets_file"
  chmod 600 "$config_file" "$secrets_file"

  jq -n \
    --slurpfile infrastructure "$config_file" \
    --slurpfile infrastructure_secrets "$secrets_file" \
    '{
      infrastructure: $infrastructure[0],
      infrastructure_secrets: $infrastructure_secrets[0]
    }' >"$handoff_file"
  chmod 600 "$handoff_file"
  PLATFORM_HANDOFF_FILE=$handoff_file
}

platform_args() {
  PLATFORM_ARGS=("${PLATFORM_VAR_ARGS[@]}" "-var-file=$PLATFORM_HANDOFF_FILE")
}

saved_plan() {
  local directory=$1 plan_file=$2 label=$3
  shift 3

  make_temp_dir
  if ! terraform -chdir="$directory" plan -input=false -out="$plan_file" "$@" \
    >"$TMP_DIR/${label}-plan.log" 2>&1; then
    die "${label} plan failed; output was withheld because provider plan output can contain sensitive values"
  fi

  terraform -chdir="$directory" show -json "$plan_file" | jq -r --arg label "$label" '
    [.resource_changes[]?.change.actions] as $changes |
    "\($label) plan: create=\($changes | map(select(index("create") != null)) | length) " +
    "update=\($changes | map(select(index("update") != null)) | length) " +
    "delete=\($changes | map(select(index("delete") != null)) | length) " +
    "read=\($changes | map(select(index("read") != null)) | length)"
  '
}

smoke_check() {
  local resource_group cluster_name subscription kubeconfig namespace deployment
  resource_group=$(jq -er '.infrastructure.resource_group_name' "$PLATFORM_HANDOFF_FILE")
  cluster_name=$(jq -er '.infrastructure.cluster_name' "$PLATFORM_HANDOFF_FILE")
  subscription=$(jq -er '.infrastructure.subscription_id' "$PLATFORM_HANDOFF_FILE")
  kubeconfig="$TMP_DIR/kubeconfig"
  install -m 600 /dev/null "$kubeconfig"

  az aks get-credentials \
    --subscription "$subscription" \
    --resource-group "$resource_group" \
    --name "$cluster_name" \
    --admin \
    --overwrite-existing \
    --file "$kubeconfig" >/dev/null

  kubectl --kubeconfig "$kubeconfig" wait --for=condition=Ready nodes --all --timeout=5m
  kubectl --kubeconfig "$kubeconfig" get nodes
  kubectl --kubeconfig "$kubeconfig" get namespaces
  kubectl --kubeconfig "$kubeconfig" get deployments --all-namespaces
  kubectl --kubeconfig "$kubeconfig" wait \
    --for=condition=Available deployments --all --all-namespaces --timeout=10m
  while IFS=$'\t' read -r namespace deployment; do
    kubectl --kubeconfig "$kubeconfig" --namespace "$namespace" rollout status \
      "deployment/$deployment" --timeout=10m
  done < <(
    kubectl --kubeconfig "$kubeconfig" get deployments --all-namespaces -o json |
      jq -r '.items[] | [.metadata.namespace, .metadata.name] | @tsv'
  )
}

state_count() {
  local directory=$1
  local resources
  if resources=$(terraform -chdir="$directory" state list 2>/dev/null); then
    if [[ -z "$resources" ]]; then
      printf '0'
    else
      printf '%s\n' "$resources" | wc -l | tr -d ' '
    fi
  else
    printf 'unavailable'
  fi
}

command=${1:-}
case "$command" in
  init)
    require_commands terraform
    prepare_inputs false
    init_roots
    ;;
  plan)
    require_commands terraform jq
    prepare_inputs true
    init_roots
    make_temp_dir
    saved_plan "$INFRA_DIR" "$TMP_DIR/infrastructure.tfplan" infrastructure \
      "${INFRA_VAR_ARGS[@]}"
    if infra_outputs_exist; then
      create_platform_handoff
      platform_args
      saved_plan "$PLATFORM_DIR" "$TMP_DIR/platform.tfplan" platform \
        "${PLATFORM_ARGS[@]}"
    else
      printf 'Infrastructure outputs do not exist yet; skipping the platform plan.\n'
    fi
    ;;
  apply)
    require_commands az terraform jq kubectl
    az account show --output none >/dev/null
    prepare_inputs true
    init_roots
    make_temp_dir

    saved_plan "$INFRA_DIR" "$TMP_DIR/infrastructure.tfplan" infrastructure \
      "${INFRA_VAR_ARGS[@]}"
    terraform -chdir="$INFRA_DIR" apply -input=false "$TMP_DIR/infrastructure.tfplan"

    create_platform_handoff
    platform_args
    saved_plan "$PLATFORM_DIR" "$TMP_DIR/platform.tfplan" platform \
      "${PLATFORM_ARGS[@]}"
    terraform -chdir="$PLATFORM_DIR" apply -input=false "$TMP_DIR/platform.tfplan"
    smoke_check
    ;;
  destroy)
    [[ "${AZURE_ALLOW_DATA_DESTROY:-}" == true ]] || \
      die "set AZURE_ALLOW_DATA_DESTROY=true to destroy the Azure stack"
    require_commands az terraform jq
    az account show --output none >/dev/null
    prepare_inputs true
    init_roots
    infra_outputs_exist || die "infrastructure outputs are required to destroy the platform stage safely"
    create_platform_handoff
    platform_args

    saved_plan "$PLATFORM_DIR" "$TMP_DIR/platform-destroy.tfplan" platform-destroy \
      -destroy "${PLATFORM_ARGS[@]}"
    terraform -chdir="$PLATFORM_DIR" apply -input=false "$TMP_DIR/platform-destroy.tfplan"

    saved_plan "$INFRA_DIR" "$TMP_DIR/infrastructure-destroy.tfplan" infrastructure-destroy \
      -destroy "${INFRA_VAR_ARGS[@]}" -var=protect_data_resources=false
    terraform -chdir="$INFRA_DIR" apply -input=false "$TMP_DIR/infrastructure-destroy.tfplan"
    ;;
  status)
    require_commands az terraform jq kubectl
    az account show --output none >/dev/null
    prepare_inputs false
    init_roots
    printf 'Infrastructure resources: %s\n' "$(state_count "$INFRA_DIR")"
    printf 'Platform resources: %s\n' "$(state_count "$PLATFORM_DIR")"
    if infra_outputs_exist; then
      create_platform_handoff
      smoke_check
    else
      printf 'Infrastructure outputs are not available; skipping Kubernetes status.\n'
    fi
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac
