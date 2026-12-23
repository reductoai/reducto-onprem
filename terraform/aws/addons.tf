#
# Shared addons + Reducto release.
# Portable modules live in ../shared/; this file wires them into the AWS stack.
#

module "addon_keda" {
  source = "../shared/addon-keda"

  enabled       = true
  namespace     = "keda"
  chart_version = "2.18.3"
  timeout       = var.helm_release_timeout
  values_files = [
    "${path.module}/../../helm/addon-values/keda/base.yaml",
    "${path.module}/../../helm/addon-values/keda/aws.yaml",
  ]

  depends_on = [
    module.eks,
    helm_release.aws_load_balancer_controller,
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
    "${path.module}/../../helm/addon-values/datadog/aws.yaml",
  ]

  depends_on = [module.eks, kubectl_manifest.monitoring_ns]
}

#
# Reducto release
#
locals {
  pinned_chart_version  = chomp(file("${path.module}/../../helm/reducto-values/CHART_VERSION"))
  reducto_chart_version = coalesce(var.reducto_helm_chart_version, local.pinned_chart_version)

  aws_env_vars = {
    DATABASE_URL = local.pooled_database_url
    BUCKET       = aws_s3_bucket.reducto_storage.bucket
  }

  aws_extra_values = [
    <<-EOT
      serviceAccount:
        annotations:
          eks.amazonaws.com/role-arn: ${aws_iam_role.reducto.arn}
    EOT
  ]
}

module "reducto" {
  count  = var.enable_reducto ? 1 : 0
  source = "../shared/reducto-release"

  chart_oci     = var.reducto_helm_chart
  chart_version = local.reducto_chart_version
  repo_username = var.reducto_helm_repo_username
  repo_password = var.reducto_helm_repo_password

  reducto_host = var.reducto_host
  database_url = local.pooled_database_url
  bucket_name  = aws_s3_bucket.reducto_storage.bucket
  disable_auth = var.disable_auth
  timeout      = var.helm_release_timeout
  redis_url    = local.elasticache_url

  set_elasticache_url = var.enable_elasticache

  cloud_env_vars = local.aws_env_vars
  extra_values = concat(
    local.aws_extra_values,
    length(module.addon_datadog.otel_env_vars) == 0 ? [] : [yamlencode({ env = module.addon_datadog.otel_env_vars })],
    # When ingress-nginx isn't installed there's no controller/issuer to back
    # the chart's Ingress, so skip it; reach the http Service via port-forward
    # or an upstream LB instead.
    var.enable_ingress_nginx ? [] : [yamlencode({ ingress = { enabled = false } })],
    # Optional image override (private mirror / air-gapped / direct-ECR pulls).
    # IfNotPresent so a cached image survives short-lived registry tokens.
    # Image-pull-secret wiring (when the registry needs auth) is left to the
    # operator — e.g. attach it to the ServiceAccount.
    var.image_repository_override == "" ? [] : [yamlencode({
      image = {
        repository     = var.image_repository_override
        tag            = var.image_tag_override
        pullPolicy     = "IfNotPresent"
        pullSecretName = var.image_pull_secret_name
      }
    })],
    # Cluster part of the agent-service sandbox values (agent-sandbox.tf).
    # Reading the module output also orders the release after the controller,
    # CRDs, deny-all, and admission policies. Before the operator's files, so
    # those can override it.
    var.enable_agent_sandbox ? [local.agent_sandbox_chart_values] : [],
    # Deployment-specific overlays are layered last and have highest
    # precedence. Keep production sizing in reviewed, environment-owned files.
    [for values_path in var.reducto_extra_values_files : file(values_path)],
  )

  values_files = concat(
    [
      "${path.module}/../../helm/reducto-values/values.yaml",
      "${path.module}/../../helm/reducto-values/aws.yaml",
    ],
    var.enable_cert_manager ? ["${path.module}/../../helm/reducto-values/aws-cert-manager.yaml"] : [],
  )

  depends_on = [
    module.eks,
    module.rds,
    aws_s3_bucket.reducto_storage,
    aws_iam_role.reducto,
    aws_elasticache_replication_group.reducto,
    helm_release.ingress_nginx,
    helm_release.karpenter,
    module.addon_keda,
    helm_release.cert_manager,
  ]
}
