# State moves for deployments adopted from the legacy reducto-onprem-infra
# root (baseline ebc8f3d). docs/legacy-parity.md lists every renamed address.
#
# A moved block does nothing when its source address isn't in state, so fresh
# installs and existing onprem-infra deployments are unaffected. A move into a
# count-indexed address needs that count to be 1, or Terraform moves the object
# and then destroys it: scripts/migrate/aws.sh writes the matching enable_*
# inputs before the first plan.

moved {
  from = helm_release.reducto[0]
  to   = module.reducto[0].helm_release.reducto
}

moved {
  from = helm_release.keda
  to   = module.addon_keda.helm_release.keda[0]
}

moved {
  from = helm_release.karpenter-crd
  to   = helm_release.karpenter_crd
}

moved {
  from = kubectl_manifest.telegraf
  to   = kubectl_manifest.telegraf_secret[0]
}

moved {
  from = kubectl_manifest.telegraf_sm
  to   = kubectl_manifest.telegraf_service_monitor[0]
}

moved {
  from = helm_release.ingress_nginx
  to   = helm_release.ingress_nginx[0]
}

moved {
  from = helm_release.cert_manager
  to   = helm_release.cert_manager[0]
}

moved {
  from = kubectl_manifest.cloudflare_api_secret
  to   = kubectl_manifest.cloudflare_api_secret[0]
}

moved {
  from = kubectl_manifest.cluster_issuer_staging
  to   = kubectl_manifest.cluster_issuer_staging[0]
}

moved {
  from = kubectl_manifest.cluster_issuer
  to   = kubectl_manifest.cluster_issuer[0]
}

moved {
  from = kubectl_manifest.monitoring_ns
  to   = kubectl_manifest.monitoring_ns[0]
}

moved {
  from = helm_release.prometheus_crds
  to   = helm_release.prometheus_crds[0]
}

moved {
  from = helm_release.kube_prometheus_stack
  to   = helm_release.kube_prometheus_stack[0]
}

moved {
  from = helm_release.telegraf
  to   = helm_release.telegraf[0]
}

moved {
  from = kubectl_manifest.datadog_secret[0]
  to   = module.addon_datadog.kubectl_manifest.datadog_secret[0]
}

moved {
  from = helm_release.datadog[0]
  to   = module.addon_datadog.helm_release.datadog[0]
}

# The reducto namespace the legacy Helm release created isn't imported here:
# Terraform only allows import blocks in the root module, and this root is also
# used as a module (examples/, customers' wrappers). scripts/migrate/aws.sh
# adds the import for the migration plan only.
