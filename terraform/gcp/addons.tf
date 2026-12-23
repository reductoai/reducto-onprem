#
# Shared addons installed into the GKE cluster.
# Cloud-neutral modules live in ../shared/ — this file wires them up.
#

module "addon_keda" {
  source = "../shared/addon-keda"

  enabled       = true
  chart_version = "2.18.3"
  timeout       = var.helm_release_timeout
  values_files = [
    "${path.module}/../../helm/addon-values/keda/base.yaml",
    "${path.module}/../../helm/addon-values/keda/gcp.yaml",
  ]

  depends_on = [module.gke]
}

module "addon_datadog" {
  source = "../shared/addon-datadog"

  enabled          = var.datadog_api_key != ""
  manage_namespace = false
  datadog_api_key  = var.datadog_api_key
  datadog_site     = var.datadog_site
  timeout          = var.helm_release_timeout
  values_files = [
    "${path.module}/../../helm/addon-values/datadog/base.yaml",
    "${path.module}/../../helm/addon-values/datadog/gcp.yaml",
  ]

  depends_on = [module.gke, kubectl_manifest.monitoring_ns]
}

#
# Reducto itself. Cloud-specific env vars are injected here; ingress class +
# annotations come from the selected native-GCE or ingress-nginx overlay; the
# cert-manager annotation is layered separately only when enabled.
#
locals {
  pinned_chart_version  = chomp(file("${path.module}/../../helm/reducto-values/CHART_VERSION"))
  reducto_chart_version = coalesce(var.reducto_helm_chart_version, local.pinned_chart_version)

  # Chart 1.12.3 is the first release that renders redis.tls.* mounts; older
  # charts drop the values silently. The same check guards the release module.
  # Compare MAJOR.MINOR.PATCH only; an unparseable version fails closed.
  redis_ca_min_chart_version = "1.12.3"
  chart_version_parts        = try([for p in regex("^(\\d+)\\.(\\d+)\\.(\\d+)", local.reducto_chart_version) : tonumber(p)], null)
  redis_ca_min_parts         = [for p in split(".", local.redis_ca_min_chart_version) : tonumber(p)]
  chart_supports_redis_ca = local.chart_version_parts == null ? false : (
    local.chart_version_parts[0] * 1000000 + local.chart_version_parts[1] * 1000 + local.chart_version_parts[2]
    >= local.redis_ca_min_parts[0] * 1000000 + local.redis_ca_min_parts[1] * 1000 + local.redis_ca_min_parts[2]
  )
  mount_managed_redis_ca = coalesce(var.mount_managed_redis_ca, local.chart_supports_redis_ca)

  gcp_env_vars = {
    GCP_PROJECT_ID        = var.project_id
    GCP_REGION            = var.region
    GCP_API_KEY           = google_apikeys_key.vision.key_string
    GCP_ACCESS_KEY_ID     = google_storage_hmac_key.s3_compatible_key.access_id
    GCP_SECRET_ACCESS_KEY = google_storage_hmac_key.s3_compatible_key.secret
  }

  # Keep the service-account JSON out of Deployment and Pod specs. The chart
  # creates a release-scoped Secret and exposes it to every Reducto workload via
  # envFrom. The value remains sensitive in Terraform state, as it did before.
  gcp_secret_env_vars = {
    GOOGLE_APPLICATION_CREDENTIALS = local.service_account_key
  }
}

module "reducto" {
  source = "../shared/reducto-release"

  chart_oci     = var.reducto_helm_chart_oci
  chart_version = local.reducto_chart_version
  repo_username = var.reducto_helm_repo_username
  repo_password = var.reducto_helm_repo_password

  reducto_host     = var.reducto_host
  database_url     = local.database_url
  bucket_name      = google_storage_bucket.private_bucket.name
  redis_url        = local.managed_redis_url
  redis_ca_cert    = local.managed_redis_ca_cert
  redis_ca_enabled = local.managed_redis_consumed
  disable_auth     = var.disable_auth
  timeout          = var.helm_release_timeout

  redis_ca_min_chart_version = local.redis_ca_min_chart_version

  backend_config = var.enable_ingress_nginx ? null : {
    name                 = "reducto-backendconfig"
    timeout_sec          = 900
    draining_timeout_sec = 300
  }

  cloud_env_vars = local.gcp_env_vars
  extra_values = concat(
    [yamlencode({
      secretEnv = {
        create     = true
        stringData = local.gcp_secret_env_vars
      }
    })],
    length(module.addon_datadog.otel_env_vars) == 0 ? [] : [yamlencode({ env = module.addon_datadog.otel_env_vars })],
    # Cluster part of the agent-service sandbox values (agent-sandbox.tf).
    # Reading the module output also orders the release after the controller,
    # CRDs, deny-all, and admission policies.
    var.enable_agent_sandbox ? [local.agent_sandbox_chart_values] : [],
    # Deployment-specific overlays are layered last and have highest precedence.
    [for values_path in var.reducto_extra_values_files : file(values_path)],
  )

  values_files = concat(
    [
      "${path.module}/../../helm/reducto-values/values.yaml",
      var.enable_ingress_nginx ? "${path.module}/../../helm/reducto-values/gcp.yaml" : "${path.module}/../../helm/reducto-values/gcp-legacy.yaml",
    ],
    var.enable_cert_manager ? ["${path.module}/../../helm/reducto-values/gcp-cert-manager.yaml"] : [],
  )

  depends_on = [
    module.gke,
    google_storage_bucket.private_bucket,
    google_redis_instance.reducto,
    module.network,
    module.addon_keda,
    helm_release.ingress_nginx,
    helm_release.cert_manager,
  ]
}
