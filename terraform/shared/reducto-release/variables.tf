variable "namespace" {
  description = "Kubernetes namespace for the Reducto release."
  type        = string
  default     = "reducto"
}

variable "release_name" {
  description = "Helm release name."
  type        = string
  default     = "reducto"
}

variable "chart_oci" {
  description = "OCI path to the Reducto Helm chart."
  type        = string
  default     = "oci://registry.reducto.ai/reducto-api/reducto"
}

variable "chart_version" {
  description = "Reducto Helm chart version. Find the latest at https://docs.reducto.ai/onprem/changelog."
  type        = string
}

variable "repo_username" {
  description = "Username for the Reducto Helm OCI registry."
  type        = string
}

variable "repo_password" {
  description = "Password for the Reducto Helm OCI registry."
  type        = string
  sensitive   = true
}

variable "reducto_host" {
  description = "Host for the Reducto ingress."
  type        = string
}

variable "database_url" {
  description = "Postgres connection URL injected as DATABASE_URL."
  type        = string
  sensitive   = true
}

variable "bucket_name" {
  description = "Object storage bucket name injected as BUCKET."
  type        = string
}

variable "redis_url" {
  description = "Optional TLS Redis connection URL injected as REDIS_URL. Keep this value in a protected Terraform state backend."
  type        = string
  default     = null
  nullable    = true
  sensitive   = true
}

variable "set_elasticache_url" {
  description = "Also inject redis_url as ELASTICACHE_URL for AWS application compatibility."
  type        = bool
  default     = false
}

variable "redis_ca_cert" {
  description = "Optional PEM bundle for a managed Redis service whose server certificate is issued by a private CA, such as GCP Memorystore. Mounted from a generated Secret so the application can verify the chain and hostname. Leave null for services with publicly rooted certificates (AWS ElastiCache, Azure Managed Redis), which the image's system trust store already covers. A CA certificate is public material, so this value is deliberately not sensitive."
  type        = string
  default     = null
  nullable    = true
}

variable "redis_ca_enabled" {
  description = "Create and mount the managed Redis CA Secret. Keep this plan-time boolean separate from computed Redis outputs so Terraform can determine resource cardinality before apply."
  type        = bool
  default     = false
}

variable "redis_ca_secret_name" {
  description = "Name of the generated Secret holding redis_ca_cert."
  type        = string
  default     = "reducto-redis-ca"
}

variable "redis_ca_mount_path" {
  description = "Absolute path the CA bundle is mounted at. The chart points the application's REDIS_CA_CERT_PATH at this path."
  type        = string
  default     = "/etc/reducto/redis-tls/ca.crt"

  validation {
    condition     = startswith(var.redis_ca_mount_path, "/")
    error_message = "redis_ca_mount_path must be an absolute path."
  }
}

variable "redis_ca_min_chart_version" {
  description = "Oldest chart release that renders redis.tls.* private-CA mounts. Older charts drop these values silently. Since 1.12.18 the chart's values schema rejects unknown keys, so a later chart that removed them would fail the render instead of skipping the mount."
  type        = string
  default     = "1.12.3"

  validation {
    condition     = can(regex("^\\d+\\.\\d+\\.\\d+$", var.redis_ca_min_chart_version))
    error_message = "redis_ca_min_chart_version must be MAJOR.MINOR.PATCH."
  }
}

variable "cloud_env_vars" {
  description = "Cloud-specific environment variables merged into the release's env block (e.g. GCP_API_KEY, AWS_REGION, etc.)."
  type        = map(string)
  default     = {}
  sensitive   = true
}

variable "values_files" {
  description = "Ordered list of paths to values files (base first, cloud overlay second). Each is loaded with file()."
  type        = list(string)
}

variable "extra_values" {
  description = "Ordered list of raw YAML blobs appended after values_files (highest precedence)."
  type        = list(string)
  default     = []
}

variable "backend_config" {
  description = "Optional GKE BackendConfig applied before the Reducto Helm release. Use this for native GKE ingress; leave null for other ingress controllers."
  type = object({
    name                 = string
    timeout_sec          = number
    draining_timeout_sec = number
  })
  default  = null
  nullable = true
}

variable "wait_for_release" {
  description = "Whether helm should wait for all resources to be ready. Off by default to match existing installs."
  type        = bool
  default     = false
}

variable "timeout" {
  description = "Timeout in seconds for Helm release operations."
  type        = number
  default     = 900
}

variable "disable_auth" {
  description = "When true, set SKIP_AUTH=true on Reducto pods so the auth middleware is bypassed. Use only for fully network-isolated deployments where access is enforced by the ingress/VPC/VPN. Default is false — the expectation is that customers provision API keys via studio.reducto.ai or their Replicated license."
  type        = bool
  default     = false
}
