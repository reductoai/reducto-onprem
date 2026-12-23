resource "helm_release" "nvidia_device_plugin" {
  count = var.enable_nvidia_device_plugin ? 1 : 0

  name       = "nvidia-device-plugin"
  repository = "https://nvidia.github.io/k8s-device-plugin"
  chart      = "nvidia-device-plugin"
  namespace  = "kube-system"
  version    = "0.17.4"
  timeout    = var.helm_release_timeout

  values = [
    file("${path.module}/../../helm/addon-values/nvidia-device-plugin/base.yaml"),
  ]

  depends_on = [module.eks]
}
