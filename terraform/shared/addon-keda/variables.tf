variable "enabled" {
  description = "Whether to install KEDA."
  type        = bool
  default     = true
}

variable "namespace" {
  description = "Namespace for KEDA."
  type        = string
  default     = "keda-system"
}

variable "chart_version" {
  description = "KEDA Helm chart version."
  type        = string
  default     = "2.15.0"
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

variable "take_ownership" {
  description = "Allow Helm to adopt existing KEDA resources. Enable only for a reviewed migration from a provider-managed KEDA installation."
  type        = bool
  default     = false
}
