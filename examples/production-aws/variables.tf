variable "region" {
  type    = string
  default = "us-east-2"
}

variable "cluster_name" {
  type    = string
  default = "reducto"
}

variable "tags" {
  type = map(string)
  default = {
    managed_by = "terraform"
  }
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

variable "cluster_endpoint_public_access_cidrs" {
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

variable "otel_datadog_api_key" {
  type      = string
  sensitive = true
}

variable "vllm_stack_hf_token" {
  type      = string
  sensitive = true
  default   = ""
}

variable "enable_agent_sandbox" {
  description = "Install the agent-service sandbox. Requires sandbox_ami_id."
  type        = bool
  default     = false
}

variable "sandbox_ami_id" {
  description = "AMI of the sandbox nodes (AL2023 EKS with gVisor baked in), required with enable_agent_sandbox."
  type        = string
  default     = ""
}
