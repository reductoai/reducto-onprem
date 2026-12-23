resource "kubectl_manifest" "monitoring_ns" {
  count = var.enable_prometheus || var.datadog_api_key != "" || var.enable_otel_collector ? 1 : 0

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

  # Provider configuration can resolve as soon as the EKS control plane exists,
  # before its creator-admin association has propagated. Do not touch the API
  # until the complete EKS module is ready.
  depends_on = [module.eks]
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
    yamlencode({
      prometheus = {
        prometheusSpec = {
          externalLabels = {
            cluster     = var.cluster_name
            environment = var.cluster_name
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
    kubectl_manifest.cluster_manifests,
    helm_release.prometheus_crds,
  ]
}

data "kubectl_filename_list" "prometheus_rules" {
  pattern = "${path.module}/manifests/prometheus/rules/*.yaml"
}

resource "kubectl_manifest" "prometheus_rules" {
  count     = var.enable_prometheus ? length(data.kubectl_filename_list.prometheus_rules.matches) : 0
  yaml_body = file(element(data.kubectl_filename_list.prometheus_rules.matches, count.index))

  depends_on = [helm_release.kube_prometheus_stack]
}
