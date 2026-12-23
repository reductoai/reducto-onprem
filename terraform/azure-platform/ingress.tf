resource "kubectl_manifest" "nginx_ingress_controller" {
  yaml_body = yamlencode({
    apiVersion = "approuting.kubernetes.azure.com/v1alpha1"
    kind       = "NginxIngressController"
    metadata = {
      name = "nginx-internal"
    }
    spec = {
      ingressClassName     = "nginx-internal"
      controllerNamePrefix = "nginx-internal"
      loadBalancerAnnotations = {
        "service.beta.kubernetes.io/azure-load-balancer-internal"        = "true"
        "service.beta.kubernetes.io/azure-load-balancer-internal-subnet" = var.infrastructure.aks_subnet_name
      }
    }
  })
}
