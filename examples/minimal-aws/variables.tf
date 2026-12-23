variable "region" {
  description = "AWS region for the disposable deployment."
  type        = string
  default     = "us-east-1"
}

variable "cluster_name" {
  description = "Unique short name for the disposable deployment. Keep this at 18 characters or fewer for IAM name limits."
  type        = string
  default     = "reducto-smoke"
}

variable "tags" {
  description = "Organization-required AWS tags, such as environment and owner."
  type        = map(string)
  default     = {}
}

variable "reducto_host" {
  description = "Hostname for the Reducto ingress."
  type        = string
  default     = "reducto.example.com"
}

variable "reducto_helm_repo_username" {
  description = "Username for the Reducto Helm registry."
  type        = string
}

variable "reducto_helm_repo_password" {
  description = "Password for the Reducto Helm registry."
  type        = string
  sensitive   = true
}

variable "cloudflare_api_token" {
  description = "Optional Cloudflare token for cert-manager DNS01."
  type        = string
  sensitive   = true
  default     = ""
}

variable "slack_webhook_url" {
  description = "Slack webhook URL for Alertmanager."
  type        = string
  sensitive   = true
}
