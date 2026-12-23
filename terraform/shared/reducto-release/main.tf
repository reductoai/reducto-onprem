resource "kubectl_manifest" "namespace" {
  yaml_body = <<-YAML
    apiVersion: v1
    kind: Namespace
    metadata:
      name: ${var.namespace}
  YAML
}

locals {
  env_map = merge(
    {
      DATABASE_URL = var.database_url
      BUCKET       = var.bucket_name
    },
    var.cloud_env_vars,
    var.redis_url == null ? {} : merge(
      { REDIS_URL = var.redis_url },
      var.set_elasticache_url ? { ELASTICACHE_URL = var.redis_url } : {},
    ),
    var.disable_auth ? { SKIP_AUTH = "true" } : {},
  )

  # A CA bundle is only meaningful for an external Redis the release actually
  # points at; the chart's bundled in-cluster Redis is plaintext.
  # The chart derives REDIS_CA_CERT_PATH from mountPath itself, so the release
  # supplies only the Secret reference. checksum feeds the pod template: a
  # rotated bundle changes it and rolls the pods onto the new trust anchor.
  # A suffix such as -3 in 1.12.20-3 is a patch of that release, so compare the
  # MAJOR.MINOR.PATCH prefix only. An unparseable version fails closed.
  chart_version_parts = try([for p in regex("^(\\d+)\\.(\\d+)\\.(\\d+)", var.chart_version) : tonumber(p)], null)
  redis_ca_min_parts  = [for p in split(".", var.redis_ca_min_chart_version) : tonumber(p)]
  chart_supports_redis_ca = local.chart_version_parts == null ? false : (
    local.chart_version_parts[0] * 1000000 + local.chart_version_parts[1] * 1000 + local.chart_version_parts[2]
    >= local.redis_ca_min_parts[0] * 1000000 + local.redis_ca_min_parts[1] * 1000 + local.redis_ca_min_parts[2]
  )

  redis_tls_values = var.redis_ca_enabled ? {
    tls = {
      existingSecret = var.redis_ca_secret_name
      key            = "ca.crt"
      mountPath      = var.redis_ca_mount_path
      checksum       = sha256(var.redis_ca_cert)
    }
  } : {}

  env_yaml = yamlencode(merge(
    { env = local.env_map },
    var.redis_url == null ? {} : {
      redis = merge({ enabled = false }, local.redis_tls_values)
    },
  ))

  ingress_yaml = <<-YAML
    ingress:
      host: ${var.reducto_host}
  YAML

  base_values = [for path in var.values_files : file(path)]
}

resource "kubectl_manifest" "redis_ca" {
  # Drive resource cardinality from a caller-owned plan-time boolean, not the
  # computed URL/certificate returned by a newly created managed Redis service.
  count = var.redis_ca_enabled ? 1 : 0

  # yamlencode rather than the heredoc style used for single-line secrets
  # elsewhere: a PEM bundle is multi-line, and interpolating it into a heredoc
  # would emit unindented continuation lines and invalid YAML.
  yaml_body = yamlencode({
    apiVersion = "v1"
    kind       = "Secret"
    metadata = {
      name      = var.redis_ca_secret_name
      namespace = kubectl_manifest.namespace.name
    }
    type = "Opaque"
    stringData = {
      "ca.crt" = var.redis_ca_cert
    }
  })
}

resource "kubectl_manifest" "backend_config" {
  count = var.backend_config == null ? 0 : 1

  yaml_body = yamlencode({
    apiVersion = "cloud.google.com/v1"
    kind       = "BackendConfig"
    metadata = {
      name      = var.backend_config.name
      namespace = kubectl_manifest.namespace.name
    }
    spec = {
      timeoutSec = var.backend_config.timeout_sec
      connectionDraining = {
        drainingTimeoutSec = var.backend_config.draining_timeout_sec
      }
    }
  })

  depends_on = [kubectl_manifest.namespace]
}

resource "helm_release" "reducto" {
  name             = var.release_name
  namespace        = kubectl_manifest.namespace.name
  create_namespace = false

  repository_username = var.repo_username
  repository_password = var.repo_password

  chart   = var.chart_oci
  version = var.chart_version
  wait    = var.wait_for_release
  timeout = var.timeout

  values = concat(
    local.base_values,
    [local.ingress_yaml, local.env_yaml],
    var.extra_values,
  )

  depends_on = [
    kubectl_manifest.namespace,
    kubectl_manifest.redis_ca,
    kubectl_manifest.backend_config,
  ]

  lifecycle {
    precondition {
      condition     = length(var.values_files) > 0
      error_message = "values_files must contain at least a base values file."
    }

    precondition {
      condition = (
        !var.redis_ca_enabled ||
        (var.redis_ca_cert != null && var.redis_url != null)
      )
      error_message = "redis_ca_enabled requires both redis_ca_cert and redis_url; the CA bundle only applies to an external Redis the release connects to."
    }

    precondition {
      condition     = var.redis_ca_cert == null || var.redis_ca_enabled
      error_message = "redis_ca_cert was supplied while redis_ca_enabled is false; enable the plan-time CA contract or remove the unused certificate."
    }

    precondition {
      condition = (
        !var.redis_ca_enabled ||
        local.chart_supports_redis_ca
      )
      error_message = "Chart ${var.chart_version} is older than ${var.redis_ca_min_chart_version} or not a MAJOR.MINOR.PATCH version, so it does not render the Redis CA mount. Pin a newer chart release or disable Redis CA consumption."
    }
  }
}
