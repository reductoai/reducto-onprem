#!/usr/bin/env bash
#
# Local and CI entrypoint for linting / rendering checks.
#
# Usage:
#   ./scripts/lint.sh            # run everything
#   ./scripts/lint.sh helm       # helm lint only
#   ./scripts/lint.sh helm-render  # render every chart+values combo
#   ./scripts/lint.sh tf         # terraform fmt/validate/tflint
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

REDUCTO_CHART="${REDUCTO_CHART:-oci://registry.reducto.ai/reducto-api/reducto}"
REDUCTO_CHART_VERSION="${REDUCTO_CHART_VERSION:-$(cat helm/reducto-values/CHART_VERSION)}"

lint_helm() {
  echo "==> helm lint (reducto overlays)"
  for overlay in helm/reducto-values/*.yaml; do
    [[ "$(basename "$overlay")" == "values.yaml" ]] && continue
    echo "  - values.yaml + $(basename "$overlay")"
    # We can't helm lint a remote OCI chart without pulling it, but helm lint-equivalent
    # validation on values files is a YAML + schema check. Defer chart-render lint to helm-render.
    python3 -c "import yaml, sys; yaml.safe_load(open('helm/reducto-values/values.yaml')); yaml.safe_load(open('$overlay'))"
  done
  echo "==> helm lint (addon overlays)"
  for addon_dir in helm/addon-values/*/; do
    for overlay in "$addon_dir"*.yaml; do
      [[ -e "$overlay" ]] || continue
      python3 -c "import yaml, sys; yaml.safe_load(open('$overlay'))"
    done
  done
  echo "helm lint: OK"
}

render_helm() {
  # Not `local` so the EXIT trap can still see it after an early return under
  # `set -e`. Defaulted via `${workdir:-}` in the trap body to stay safe with `set -u`.
  workdir="$(mktemp -d)"
  # shellcheck disable=SC2064  # intentionally expand $workdir at trap-install time
  trap 'rm -rf "${workdir:-}"' EXIT

  if [[ -n "${REDUCTO_HELM_REPO_USERNAME:-}" && -n "${REDUCTO_HELM_REPO_PASSWORD:-}" ]]; then
    local registry="${REDUCTO_CHART#oci://}"
    registry="${registry%%/*}"
    echo "==> helm registry login $registry"
    echo "$REDUCTO_HELM_REPO_PASSWORD" | helm registry login "$registry" \
      --username "$REDUCTO_HELM_REPO_USERNAME" --password-stdin
  fi

  echo "==> helm pull $REDUCTO_CHART:$REDUCTO_CHART_VERSION"
  helm pull "$REDUCTO_CHART" --version "$REDUCTO_CHART_VERSION" --destination "$workdir" --untar

  local chart_dir
  chart_dir="$(find "$workdir" -maxdepth 2 -name Chart.yaml -exec dirname {} \; | head -n1)"

  echo "==> values-schema drift check"
  python3 scripts/check_values_drift.py \
    "$chart_dir/values.yaml" \
    helm/reducto-values/values.yaml \
    helm/reducto-values/*.yaml

  for overlay in helm/reducto-values/*.yaml; do
    [[ "$(basename "$overlay")" == "values.yaml" ]] && continue
    local cloud
    cloud="$(basename "$overlay" .yaml)"
    echo "==> helm template reducto (values + $cloud)"
    helm template reducto "$chart_dir" \
      -f helm/reducto-values/values.yaml \
      -f "$overlay" > /dev/null
  done
  echo "helm render: OK"
}

lint_tf() {
  echo "==> terraform fmt"
  terraform fmt -check -recursive terraform
  echo "==> terraform validate (per root)"
  for root in terraform/gcp terraform/aws terraform/azure-infrastructure terraform/azure-platform; do
    [[ -f "$root/versions.tf" ]] || continue
    (cd "$root" && terraform init -backend=false -input=false > /dev/null && terraform validate)
  done
  if command -v tflint >/dev/null 2>&1; then
    echo "==> tflint"
    (cd terraform && tflint --init && tflint --recursive --format compact)
  fi
}

main() {
  local target="${1:-all}"
  case "$target" in
    helm)        lint_helm ;;
    helm-render) render_helm ;;
    tf)          lint_tf ;;
    all)
      lint_helm
      lint_tf
      if ! command -v helm >/dev/null 2>&1; then
        echo "skip helm-render (helm not installed)"
      elif [[ -z "${REDUCTO_HELM_REPO_USERNAME:-}" || -z "${REDUCTO_HELM_REPO_PASSWORD:-}" ]]; then
        echo "skip helm-render (REDUCTO_HELM_REPO_USERNAME/PASSWORD not set)"
      else
        render_helm
      fi
      ;;
    *)
      echo "unknown target: $target" >&2
      exit 2
      ;;
  esac
}

main "$@"
