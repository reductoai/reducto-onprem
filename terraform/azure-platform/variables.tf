variable "infrastructure" {
  description = "Non-secret outputs from the completed Azure infrastructure stage. agent_sandbox is set only when that stage's enable_agent_sandbox is true."
  type = object({
    name                         = string
    subscription_id              = string
    location                     = string
    resource_group_name          = string
    cluster_name                 = string
    cluster_node_resource_group  = string
    aks_subnet_id                = string
    aks_subnet_name              = string
    reducto_host                 = string
    private_dns_zone_name        = string
    postgres_fqdn                = string
    postgres_administrator_login = string
    storage_account_name         = string
    storage_container_name       = string
    vision_endpoint              = string
    managed_redis_enabled        = bool
    agent_sandbox = optional(object({
      node_pool_id   = string
      node_labels    = map(string)
      node_taint     = object({ key = string, value = string, effect = string })
      network_policy = string
    }))
  })

  validation {
    condition     = can(regex("^[a-zA-Z0-9-]+$", var.infrastructure.name))
    error_message = "infrastructure.name must contain only letters, numbers, and hyphens."
  }
}

variable "infrastructure_secrets" {
  description = "Sensitive application configuration from the completed Azure infrastructure stage."
  type = object({
    database_url               = string
    storage_connection_string  = string
    storage_primary_access_key = string
    vision_primary_access_key  = string
    redis_url                  = optional(string)
  })
  sensitive = true
}

variable "reducto_helm_chart_oci" {
  description = "OCI path of the Reducto Helm chart."
  type        = string
  default     = "oci://registry.reducto.ai/reducto-api/reducto"
}

variable "reducto_helm_chart_version" {
  description = "Reducto chart version. Null uses helm/reducto-values/CHART_VERSION."
  type        = string
  default     = null
  nullable    = true
}

variable "reducto_extra_values_files" {
  description = "Paths to additional Helm values files layered last, after the shared and Azure overlays. Use this for deployment-specific workload settings such as the new Reducto architecture."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for values_path in var.reducto_extra_values_files : can(file(values_path))])
    error_message = "Every reducto_extra_values_files entry must be a readable file path."
  }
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

variable "disable_auth" {
  description = "Disable Reducto application authentication. Use only on fully isolated networks with upstream access enforcement."
  type        = bool
  default     = false
}

variable "enable_keda" {
  description = "Install the pinned shared KEDA Helm release."
  type        = bool
  default     = true
}

variable "enable_prometheus" {
  description = "Install kube-prometheus-stack + Alertmanager. Enabled by default; disable only when the customer supplies an equivalent monitoring stack or deliberately accepts losing the built-in metrics and alerts."
  type        = bool
  default     = true
}

variable "slack_webhook_url" {
  description = "Slack webhook URL for Alertmanager. Leave empty to retain the stack without Slack delivery."
  type        = string
  sensitive   = true
  default     = ""
}

variable "keda_take_ownership" {
  description = "Allow the Helm KEDA release to adopt CRDs left by AKS built-in KEDA. Enable only for the first reviewed legacy migration apply, then return to false."
  type        = bool
  default     = false
}

variable "datadog_api_key" {
  description = "Datadog API key. Leave empty to skip Datadog."
  type        = string
  sensitive   = true
  default     = ""
}

variable "datadog_site" {
  description = "Datadog site."
  type        = string
  default     = "us3.datadoghq.com"
}

variable "enable_private_link_service" {
  description = "Expose the internal ingress load balancer through Azure Private Link Service."
  type        = bool
  default     = true
}

variable "internal_load_balancer_name" {
  description = "Name assigned by AKS application routing to its internal load balancer."
  type        = string
  default     = "kubernetes-internal"
}

variable "internal_load_balancer_frontend_name" {
  description = "Exact load-balancer frontend name. Null selects the first frontend after sorting by name and ID."
  type        = string
  default     = null
  nullable    = true
}

variable "internal_load_balancer_frontend_id" {
  description = "Exact existing internal load-balancer frontend resource ID. Set only during legacy migration to keep the adopted Private Link Service stable when ingress changes would defer frontend discovery."
  type        = string
  default     = null
  nullable    = true

  validation {
    condition = (
      var.internal_load_balancer_frontend_id == null ||
      can(regex("/loadBalancers/[^/]+/frontendIPConfigurations/[^/]+$", var.internal_load_balancer_frontend_id))
    )
    error_message = "internal_load_balancer_frontend_id must be a complete Azure load-balancer frontend resource ID or null."
  }
}

variable "load_balancer_readiness_timeout" {
  description = "Maximum seconds to wait for AKS application routing to create the internal load-balancer frontend."
  type        = number
  default     = 900

  validation {
    condition     = var.load_balancer_readiness_timeout >= 1
    error_message = "load_balancer_readiness_timeout must be at least one second."
  }
}

variable "helm_release_timeout" {
  description = "Timeout in seconds for Azure-owned Helm releases."
  type        = number
  default     = 900
}

#
# On-prem agent-service sandbox
#
variable "enable_agent_sandbox" {
  description = "Install the Kubernetes side of the on-prem agent-service sandbox: the reducto-kata RuntimeClass, a Cilium egress deny for the sandbox namespace, the agent-sandbox controller with its namespace, deny-all and admission policies (terraform/shared/agent-sandbox), and the cluster part of the chart's agentService.sandboxProviders.k8sAgentSandbox values. Needs an infrastructure stage applied with enable_agent_sandbox = true. The application settings that turn the agent service on are a values file in reducto_extra_values_files (docs/install/azure.md, \"Agent-service sandbox\")."
  type        = bool
  default     = false
}

variable "agent_sandbox_warm_pool_size" {
  description = "Idle sandbox pods kept ready (agentService.sandboxProviders.k8sAgentSandbox.warmPools.pi.size). Keep it above 0: a session on an empty pool waits for a cold Kata pod."
  type        = number
  default     = 2

  validation {
    condition     = var.agent_sandbox_warm_pool_size >= 1
    error_message = "agent_sandbox_warm_pool_size must be at least 1."
  }
}

variable "agent_sandbox_memory" {
  description = "Memory request and limit of each sandbox pod, in Mi or Gi. Kata sizes the pod VM from the limit and takes it from the node for the pod's lifetime, so the request equals the limit. A session that needs more is killed inside the VM."
  type        = string
  default     = "2Gi"

  validation {
    condition     = can(regex("^[1-9][0-9]*(Mi|Gi)$", var.agent_sandbox_memory))
    error_message = "agent_sandbox_memory must be a whole number of Mi or Gi, such as 2Gi or 4096Mi."
  }
}

variable "agent_sandbox_cpu" {
  description = "CPU request and limit of each sandbox pod. Kata gives the pod VM the limit rounded up to whole vCPUs, so the request equals the limit and the scheduler reserves what the VM gets."
  type        = string
  default     = "1"

  validation {
    condition     = can(regex("^[1-9][0-9]*m?$", var.agent_sandbox_cpu))
    error_message = "agent_sandbox_cpu must be whole CPUs or millicores, such as 1, 2 or 1500m."
  }
}

variable "agent_sandbox_runtime_class_overhead" {
  description = "podFixed overhead of the reducto-kata RuntimeClass (Kata shim, Cloud Hypervisor, virtiofsd on the host). Leave memory unset: Terraform takes it from Microsoft's reference table for agent_sandbox_memory (256Mi for a 2Gi pod VM, 374Mi for 4Gi, 512Mi for 8Gi)."
  type = object({
    cpu    = optional(string, "250m")
    memory = optional(string)
  })
  default = {}
}
