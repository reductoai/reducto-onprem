resource "helm_release" "ingress_nginx" {
  count = var.enable_ingress_nginx ? 1 : 0

  name             = "ingress-nginx"
  repository       = "https://kubernetes.github.io/ingress-nginx"
  chart            = "ingress-nginx"
  version          = "4.14.1"
  namespace        = "ingress-nginx"
  create_namespace = true
  timeout          = var.helm_release_timeout

  values = concat(
    [
      file("${path.module}/../../helm/addon-values/ingress-nginx/base.yaml"),
      file("${path.module}/../../helm/addon-values/ingress-nginx/aws.yaml"),
    ],
    # ServiceMonitor requires the Prometheus Operator CRD, which we only install
    # when enable_prometheus is true. Skip the knob otherwise so ingress-nginx
    # can come up on a cluster without prometheus.
    var.enable_prometheus ? [yamlencode({
      controller = {
        metrics = {
          serviceMonitor = {
            enabled = true
          }
        }
      }
    })] : []
  )

  depends_on = [
    helm_release.aws_load_balancer_controller,
    module.eks,
    # Keep NAT gateways/routes available until the in-cluster load-balancer
    # controller has removed the NLB and its Kubernetes finalizers.
    module.vpc,
    helm_release.kube_prometheus_stack,
  ]
}
