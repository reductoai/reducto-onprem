resource "kubectl_manifest" "monitoring_ns" {
  count     = var.enabled && var.manage_namespace ? 1 : 0
  yaml_body = <<-YAML
    apiVersion: v1
    kind: Namespace
    metadata:
      labels:
        name: ${var.namespace}
      name: ${var.namespace}
    spec:
      finalizers:
        - kubernetes
  YAML
}

resource "kubectl_manifest" "datadog_secret" {
  count     = var.enabled ? 1 : 0
  yaml_body = <<-YAML
    apiVersion: v1
    kind: Secret
    metadata:
      name: datadog-secret
      namespace: ${var.namespace}
    type: Opaque
    stringData:
      api-key: ${var.datadog_api_key}
  YAML

  depends_on = [kubectl_manifest.monitoring_ns]
}

resource "helm_release" "datadog" {
  count = var.enabled ? 1 : 0

  name             = "datadog"
  repository       = "https://helm.datadoghq.com"
  chart            = "datadog"
  version          = var.chart_version
  namespace        = var.namespace
  create_namespace = false
  wait             = false
  timeout          = var.timeout

  values = concat(
    [for p in var.values_files : file(p)],
    [
      <<-YAML
        datadog:
          site: ${var.datadog_site}
      YAML
    ],
  )

  depends_on = [kubectl_manifest.datadog_secret]
}
