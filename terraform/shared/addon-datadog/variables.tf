variable "enabled" {
  description = "Whether to install the Datadog agent. Pass false (the default) to skip."
  type        = bool
  default     = false
}

variable "namespace" {
  description = "Namespace for Datadog + its dependencies."
  type        = string
  default     = "monitoring"
}

variable "manage_namespace" {
  description = "Whether this module should create and own the monitoring namespace. Set false when the cloud root already manages it."
  type        = bool
  default     = true
}

variable "chart_version" {
  description = "Datadog Helm chart version."
  type        = string
  default     = "3.133.0"
}

variable "datadog_api_key" {
  description = "Datadog API key."
  type        = string
  sensitive   = true
  default     = ""
}

variable "datadog_site" {
  description = "Datadog site."
  type        = string
  default     = "us3.datadoghq.com"
}

variable "values_files" {
  description = "Ordered list of values file paths (base + cloud overlay)."
  type        = list(string)
}

variable "timeout" {
  description = "Timeout in seconds for Helm release operations."
  type        = number
  default     = 900
}
