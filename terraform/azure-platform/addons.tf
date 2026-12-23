module "addon_keda" {
  source = "../shared/addon-keda"

  enabled        = var.enable_keda
  chart_version  = "2.18.3"
  timeout        = var.helm_release_timeout
  take_ownership = var.keda_take_ownership
  values_files = [
    "${path.module}/../../helm/addon-values/keda/base.yaml",
    "${path.module}/../../helm/addon-values/keda/azure.yaml",
  ]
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
    "${path.module}/../../helm/addon-values/datadog/azure.yaml",
  ]

  depends_on = [kubectl_manifest.monitoring_ns]
}

resource "kubectl_manifest" "monitoring_ns" {
  count = var.enable_prometheus || var.datadog_api_key != "" ? 1 : 0

  yaml_body = <<-YAML
    apiVersion: v1
    kind: Namespace
    metadata:
      labels:
        name: monitoring
      name: monitoring
    spec:
      finalizers:
        - kubernetes
  YAML

  depends_on = [kubectl_manifest.nginx_ingress_controller]
}

resource "helm_release" "prometheus_crds" {
  count = var.enable_prometheus ? 1 : 0

  name             = "prometheus-operator-crds"
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "prometheus-operator-crds"
  version          = "26.0.0"
  namespace        = "monitoring"
  create_namespace = false
  timeout          = var.helm_release_timeout

  depends_on = [kubectl_manifest.monitoring_ns]
}

resource "helm_release" "kube_prometheus_stack" {
  count = var.enable_prometheus ? 1 : 0

  name             = "prometheus-stack"
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = "81.2.2"
  namespace        = "monitoring"
  create_namespace = false
  timeout          = var.helm_release_timeout

  values = [
    file("${path.module}/../../helm/addon-values/prometheus/base.yaml"),
    file("${path.module}/../../helm/addon-values/prometheus/azure.yaml"),
    yamlencode({
      prometheus = {
        prometheusSpec = {
          externalLabels = {
            cluster     = var.infrastructure.cluster_name
            environment = var.infrastructure.name
          }
        }
      }
      alertmanager = {
        config = {
          global = merge(
            { resolve_timeout = "1m" },
            var.slack_webhook_url == "" ? {} : { slack_api_url = var.slack_webhook_url },
          )
          receivers = [
            { name = "blackhole", slack_configs = [] },
            {
              name = "reducto-alerts"
              slack_configs = var.slack_webhook_url == "" ? [] : [{
                channel       = "#reducto-alerts"
                send_resolved = true
              }]
            },
          ]
        }
      }
    })
  ]

  depends_on = [
    kubectl_manifest.monitoring_ns,
    helm_release.prometheus_crds,
  ]
}

locals {
  pinned_chart_version  = chomp(file("${path.module}/../../helm/reducto-values/CHART_VERSION"))
  reducto_chart_version = coalesce(var.reducto_helm_chart_version, local.pinned_chart_version)

  azure_env_vars = {
    AZURE_STORAGE_CONTAINER         = var.infrastructure.storage_container_name
    AZURE_STORAGE_ACCOUNT_NAME      = var.infrastructure.storage_account_name
    AZURE_STORAGE_CONNECTION_STRING = var.infrastructure_secrets.storage_connection_string
    AZURE_STORAGE_ACCOUNT_KEY       = var.infrastructure_secrets.storage_primary_access_key
    AZURE_VISION_ENDPOINT           = var.infrastructure.vision_endpoint
    AZURE_VISION_KEY                = var.infrastructure_secrets.vision_primary_access_key
    # Azure Managed Redis requires multi-key Lua scripts to stay in one slot.
    # The application applies this tag to Streaq queue keys only.
    STREAQ_REDIS_HASH_TAG = "reducto-streaq"
  }

  managed_redis_url = var.infrastructure.managed_redis_enabled ? var.infrastructure_secrets.redis_url : null
}

module "reducto" {
  source = "../shared/reducto-release"

  chart_oci     = var.reducto_helm_chart_oci
  chart_version = local.reducto_chart_version
  repo_username = var.reducto_helm_repo_username
  repo_password = var.reducto_helm_repo_password

  reducto_host     = var.infrastructure.reducto_host
  database_url     = var.infrastructure_secrets.database_url
  bucket_name      = var.infrastructure.storage_container_name
  disable_auth     = var.disable_auth
  timeout          = var.helm_release_timeout
  wait_for_release = var.enable_private_link_service
  redis_url        = local.managed_redis_url

  cloud_env_vars = local.azure_env_vars
  extra_values = concat(
    [yamlencode({
      ingress = {
        annotations = {
          "nginx.ingress.kubernetes.io/server-alias" = "*.${var.infrastructure.private_dns_zone_name}"
        }
      }
    })],
    length(module.addon_datadog.otel_env_vars) == 0 ? [] : [yamlencode({ env = module.addon_datadog.otel_env_vars })],
    # Agent sandbox (agent-sandbox.tf): empty unless enable_agent_sandbox.
    local.agent_sandbox_values,
    # Deployment-specific overlays are layered last and have highest precedence.
    [for values_path in var.reducto_extra_values_files : file(values_path)],
  )
  values_files = [
    "${path.module}/../../helm/reducto-values/values.yaml",
    "${path.module}/../../helm/reducto-values/azure.yaml",
  ]

  depends_on = [
    kubectl_manifest.nginx_ingress_controller,
    module.addon_keda,
    # Egress from the sandbox namespace is denied before the chart creates
    # its warm pool. The shared module is ordered through its values output.
    kubectl_manifest.agent_sandbox_cilium_egress_deny,
  ]
}
