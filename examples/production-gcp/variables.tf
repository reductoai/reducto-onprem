variable "project_id" {
  type = string
}

variable "reducto_host" {
  type = string
}

variable "reducto_helm_repo_username" {
  type = string
}

variable "reducto_helm_repo_password" {
  type      = string
  sensitive = true
}

variable "cloudflare_api_token" {
  type      = string
  sensitive = true
}

variable "slack_webhook_url" {
  type      = string
  sensitive = true
}

variable "control_plane_allowed_cidrs" {
  type    = list(string)
  default = ["203.0.113.0/24"]
}

variable "datadog_api_key" {
  type      = string
  sensitive = true
  default   = ""
}

variable "otel_host" {
  type    = string
  default = ""
}

variable "otel_auth_token" {
  type      = string
  sensitive = true
  default   = ""
}

variable "vllm_stack_hf_token" {
  type      = string
  sensitive = true
  default   = ""
}

variable "enable_managed_redis" {
  description = "Provision private Memorystore for Redis and use it instead of bundled Redis."
  type        = bool
  default     = true
}

variable "managed_redis_tier" {
  description = "Memorystore tier."
  type        = string
  default     = "STANDARD_HA"
}

variable "managed_redis_memory_size_gb" {
  description = "Memorystore capacity in GiB."
  type        = number
  default     = 5
}

variable "enable_dataplane_v2" {
  description = "Create the GKE cluster with Dataplane V2. Set it before the first apply: on an existing cluster without it, turning it on replaces the cluster."
  type        = bool
  default     = false
}

variable "enable_agent_sandbox" {
  description = "Install the agent-service sandbox. Requires enable_dataplane_v2."
  type        = bool
  default     = false
}
