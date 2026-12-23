resource "helm_release" "keda" {
  count = var.enabled ? 1 : 0

  name             = "keda"
  repository       = "https://kedacore.github.io/charts"
  chart            = "keda"
  version          = var.chart_version
  namespace        = var.namespace
  create_namespace = true
  timeout          = var.timeout
  take_ownership   = var.take_ownership

  values = [for p in var.values_files : file(p)]
}
