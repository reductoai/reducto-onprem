resource "kubectl_manifest" "telegraf_secret" {
  count = var.enable_prometheus ? 1 : 0

  yaml_body = <<-YAML
    apiVersion: v1
    kind: Secret
    metadata:
      name: telegraf
      namespace: monitoring
    type: Opaque
    data:
      DATABASE_URL: ${base64encode(local.database_url)}
  YAML

  depends_on = [kubectl_manifest.monitoring_ns]
}

resource "helm_release" "telegraf" {
  count = var.enable_prometheus ? 1 : 0

  name             = "telegraf"
  repository       = "https://helm.influxdata.com"
  chart            = "telegraf"
  version          = "1.8.55"
  namespace        = "monitoring"
  create_namespace = false
  timeout          = var.helm_release_timeout

  values = [
    file("${path.module}/../../helm/addon-values/telegraf/base.yaml"),
    file("${path.module}/../../helm/addon-values/telegraf/gcp.yaml"),
  ]

  depends_on = [
    kubectl_manifest.monitoring_ns,
    kubectl_manifest.telegraf_secret,
    helm_release.kube_prometheus_stack,
  ]
}

resource "kubectl_manifest" "telegraf_service_monitor" {
  count = var.enable_prometheus ? 1 : 0

  yaml_body = <<-YAML
    apiVersion: monitoring.coreos.com/v1
    kind: ServiceMonitor
    metadata:
      name: telegraf
      namespace: monitoring
    spec:
      endpoints:
        - path: /metrics
          port: prometheus-client
      selector:
        matchLabels:
          app.kubernetes.io/instance: telegraf
          app.kubernetes.io/name: telegraf
  YAML

  depends_on = [
    helm_release.prometheus_crds,
    helm_release.kube_prometheus_stack,
  ]
}
