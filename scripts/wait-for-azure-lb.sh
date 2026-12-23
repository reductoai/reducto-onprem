#!/usr/bin/env bash
set -euo pipefail

for command in az jq; do
  if ! command -v "${command}" >/dev/null 2>&1; then
    echo "wait-for-azure-lb: required command not found: ${command}" >&2
    exit 1
  fi
done

query="$(cat)"
subscription_id="$(jq -er '.subscription_id' <<<"${query}")"
resource_group="$(jq -er '.resource_group' <<<"${query}")"
load_balancer="$(jq -er '.load_balancer' <<<"${query}")"
frontend_name="$(jq -r '.frontend_name // ""' <<<"${query}")"
timeout_seconds="$(jq -er '.timeout_seconds // "900" | tonumber' <<<"${query}")"

if (( timeout_seconds < 1 )); then
  echo "wait-for-azure-lb: timeout_seconds must be at least one" >&2
  exit 1
fi

deadline=$((SECONDS + timeout_seconds))

while (( SECONDS < deadline )); do
  frontends="$(
    az network lb frontend-ip list \
      --subscription "${subscription_id}" \
      --resource-group "${resource_group}" \
      --lb-name "${load_balancer}" \
      --output json 2>/dev/null || true
  )"

  if [[ -n "${frontends}" ]] && jq -e 'type == "array" and length > 0' >/dev/null 2>&1 <<<"${frontends}"; then
    if [[ -n "${frontend_name}" ]]; then
      frontend="$(jq -c --arg name "${frontend_name}" '[.[] | select(.name == $name)] | sort_by(.name, .id) | first // empty' <<<"${frontends}")"
    else
      frontend="$(jq -c 'sort_by(.name, .id) | first // empty' <<<"${frontends}")"
    fi

    if [[ -n "${frontend}" ]] && jq -e '.id != null and .name != null' >/dev/null 2>&1 <<<"${frontend}"; then
      jq -cn \
        --arg id "$(jq -r '.id' <<<"${frontend}")" \
        --arg name "$(jq -r '.name' <<<"${frontend}")" \
        --arg load_balancer_name "${load_balancer}" \
        '{id: $id, name: $name, load_balancer_name: $load_balancer_name}'
      exit 0
    fi
  fi

  remaining=$((deadline - SECONDS))
  if (( remaining < 10 )); then
    sleep "${remaining}"
  else
    sleep 10
  fi
done

if [[ -n "${frontend_name}" ]]; then
  detail=" frontend '${frontend_name}'"
else
  detail=" a frontend"
fi

echo "wait-for-azure-lb: timed out after ${timeout_seconds}s waiting for${detail} on load balancer '${load_balancer}' in resource group '${resource_group}'" >&2
exit 1
