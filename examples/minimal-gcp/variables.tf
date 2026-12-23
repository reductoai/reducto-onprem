variable "project_id" {
  description = "GCP project for the CI test run."
  type        = string
}

variable "reducto_host" {
  description = "Hostname for the Reducto ingress."
  type        = string
  default     = "reducto.example.com"
}

variable "reducto_helm_repo_username" {
  description = "Username for the Reducto Helm OCI registry."
  type        = string
}

variable "reducto_helm_repo_password" {
  description = "Password for the Reducto Helm OCI registry."
  type        = string
  sensitive   = true
}

variable "enable_managed_redis" {
  description = "Include private Memorystore in the disposable deployment."
  type        = bool
  default     = false
}
