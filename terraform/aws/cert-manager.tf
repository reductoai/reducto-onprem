resource "helm_release" "cert_manager" {
  count = var.enable_cert_manager ? 1 : 0

  name             = "cert-manager"
  repository       = "https://charts.jetstack.io"
  chart            = "cert-manager"
  version          = "v1.19.2"
  namespace        = "cert-manager"
  create_namespace = true
  timeout          = var.helm_release_timeout

  values = [
    file("${path.module}/../../helm/addon-values/cert-manager/base.yaml"),
    file("${path.module}/../../helm/addon-values/cert-manager/aws.yaml"),
  ]

  depends_on = [
    module.eks,
    helm_release.aws_load_balancer_controller,
    kubectl_manifest.karpenter_node_pool,
  ]

  lifecycle {
    precondition {
      condition     = var.cloudflare_api_token != ""
      error_message = "cloudflare_api_token must be set when enable_cert_manager is true."
    }
  }
}

resource "kubectl_manifest" "cloudflare_api_secret" {
  count = var.enable_cert_manager ? 1 : 0

  yaml_body = <<-YAML
    apiVersion: v1
    kind: Secret
    metadata:
      namespace: cert-manager
      name: cloudflare-api-token-secret
    type: Opaque
    stringData:
      api-token: ${var.cloudflare_api_token}
  YAML

  depends_on = [helm_release.cert_manager]
}

resource "kubectl_manifest" "cluster_issuer_staging" {
  count = var.enable_cert_manager ? 1 : 0

  yaml_body = <<-YAML
    apiVersion: cert-manager.io/v1
    kind: ClusterIssuer
    metadata:
      name: letsencrypt-staging
    spec:
      acme:
        server: https://acme-staging-v02.api.letsencrypt.org/directory
        email: ${var.reducto_helm_repo_username}
        privateKeySecretRef:
          name: letsencrypt-staging
        solvers:
          - dns01:
              cloudflare:
                apiTokenSecretRef:
                  name: cloudflare-api-token-secret
                  key: api-token
  YAML

  depends_on = [helm_release.cert_manager]
}

resource "kubectl_manifest" "cluster_issuer" {
  count = var.enable_cert_manager ? 1 : 0

  yaml_body = <<-YAML
    apiVersion: cert-manager.io/v1
    kind: ClusterIssuer
    metadata:
      name: letsencrypt-prod
    spec:
      acme:
        server: https://acme-v02.api.letsencrypt.org/directory
        email: ${var.reducto_helm_repo_username}
        privateKeySecretRef:
          name: letsencrypt-prod
        solvers:
          - dns01:
              cloudflare:
                apiTokenSecretRef:
                  name: cloudflare-api-token-secret
                  key: api-token
  YAML

  depends_on = [helm_release.cert_manager]
}
