variable "name" {
  description = "Short lowercase prefix used in Azure resource names."
  type        = string
  default     = "reducto"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,22}[a-z0-9]$", var.name))
    error_message = "name must be 3-24 lowercase alphanumeric or hyphen characters and begin and end with an alphanumeric character."
  }
}

variable "subscription_id" {
  description = "Azure subscription ID."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group in which the Azure infrastructure is created."
  type        = string
  default     = "reducto"
}

variable "location" {
  description = "Azure region with Availability Zones, PostgreSQL Flexible Server, and the selected VM sizes."
  type        = string
  default     = "westus3"
}

variable "address_space" {
  description = "Address space for the Reducto virtual network."
  type        = string
  default     = "10.201.0.0/16"
}

variable "kubernetes_version" {
  description = "AKS Kubernetes version. Null lets Azure select the current default; pin this in production."
  type        = string
  default     = null
  nullable    = true
}

variable "default_node_pool_vm_size" {
  description = "VM size for the AKS system node pool."
  type        = string
  default     = "Standard_D2s_v3"
}

variable "default_node_pool_min_count" {
  description = "Minimum nodes in the AKS system pool."
  type        = number
  default     = 1
}

variable "default_node_pool_max_count" {
  description = "Maximum nodes in the AKS system pool."
  type        = number
  default     = 5
}

variable "default_node_pool_only_critical_addons" {
  description = "Taint the AKS system pool so only critical add-ons run on it. Legacy reducto-onprem-azure clusters have no taint: set false when migrating one, and turn it on later as a separate change, which rotates the pool."
  type        = bool
  default     = true
}

variable "reducto_node_pool_vm_size" {
  description = "Compute-optimized amd64 VM size for Reducto workers."
  type        = string
  default     = "Standard_F16s_v2"
}

variable "reducto_node_pool_min_count" {
  description = "Minimum nodes in the Reducto application pool."
  type        = number
  default     = 4
}

variable "reducto_node_pool_max_count" {
  description = "Maximum nodes in the Reducto application pool."
  type        = number
  default     = 50
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "IPv4 CIDRs authorized to access the public AKS API endpoint. The VNet address space remains authorized for in-network access."
  type        = list(string)
  default     = []
}

variable "aks_builtin_keda_enabled" {
  description = "AKS-managed KEDA state during legacy migration. Set to false for the infrastructure handoff that disables legacy built-in KEDA, and keep it false afterwards: AKS keeps reporting the disabled profile, so null would plan a change on every run. Null omits the profile for fresh deployments."
  type        = bool
  default     = null
  nullable    = true
}

variable "postgres_version" {
  description = "PostgreSQL Flexible Server major version."
  type        = string
  default     = "16"
}

variable "postgres_password_length" {
  description = "Length of the generated PostgreSQL administrator password. Use 16 for initial legacy state adoption."
  type        = number
  default     = 24

  validation {
    condition     = var.postgres_password_length >= 16
    error_message = "postgres_password_length must be at least 16."
  }
}

variable "postgres_storage_mb" {
  description = "Storage size for PostgreSQL Flexible Server."
  type        = number
  default     = 32768
}

variable "postgres_sku_name" {
  description = "PostgreSQL Flexible Server SKU. Use General Purpose or Memory Optimized when PgBouncer is enabled."
  type        = string
  default     = "GP_Standard_D4ads_v5"
}

variable "postgres_storage_tier" {
  description = "PostgreSQL Flexible Server storage tier."
  type        = string
  default     = "P15"
}

variable "postgres_high_availability_mode" {
  description = "SameZone, ZoneRedundant, or an empty string to disable PostgreSQL high availability."
  type        = string
  default     = "SameZone"

  validation {
    condition     = contains(["", "SameZone", "ZoneRedundant"], var.postgres_high_availability_mode)
    error_message = "postgres_high_availability_mode must be SameZone, ZoneRedundant, or empty."
  }
}

variable "postgres_pgbouncer_enabled" {
  description = "Enable the managed PgBouncer connection pooler."
  type        = bool
  default     = true
}

variable "storage_account_replication_type" {
  description = "Azure Storage replication type. Use ZRS or GRS for stronger production durability."
  type        = string
  default     = "LRS"
}

#
# Azure Managed Redis
#
variable "enable_managed_redis" {
  description = "Provision Azure Managed Redis with a private endpoint and wire its TLS URL to Reducto. Opt in when using the new Reducto architecture or another Redis-backed feature."
  type        = bool
  default     = false
}

variable "managed_redis_sku_name" {
  description = "Azure Managed Redis SKU. Balanced_B0 is suitable for small installations and disposable tests; size this for production throughput."
  type        = string
  default     = "Balanced_B0"
}

variable "managed_redis_high_availability_enabled" {
  description = "Enable Azure Managed Redis high availability. Disable only for disposable environments."
  type        = bool
  default     = true
}

variable "private_dns_zone_name" {
  description = "Private DNS zone for the Reducto API."
  type        = string
  default     = "reductoai.onprem"
}

variable "reducto_api_subdomain" {
  description = "Subdomain within private_dns_zone_name for the Reducto API."
  type        = string
  default     = "reducto"
}

variable "protect_data_resources" {
  description = "Create Azure CanNotDelete locks on PostgreSQL and Storage. Unlike Terraform prevent_destroy, a raw terraform destroy can plan removal of these managed locks followed by the protected resources; use the guarded repository destroy workflow and restrict direct destroy access. Disable only for disposable environments or an explicitly approved teardown."
  type        = bool
  default     = true
}

#
# On-prem agent-service sandbox
#
variable "enable_cilium_dataplane" {
  description = "Run AKS on Azure CNI powered by Cilium (network_data_plane and network_policy cilium) instead of Azure Network Policy Manager. The IP mode stays Azure CNI Node Subnet unless cilium_pod_cidr is set. Required by enable_agent_sandbox. On an existing cluster, turn it on with the documented az aks update first: it is an in-place data plane update that reimages every node pool at once and enforces no NetworkPolicy until it ends. Turning it off again REPLACES the cluster. Read \"Agent-service sandbox\" in the Azure install guide first; set it on fresh installs that may run the agent service."
  type        = bool
  default     = false
}

variable "cilium_pod_cidr" {
  description = "Opt a NEW cluster into Azure CNI Overlay with this pod CIDR (for example 10.244.0.0/16), used only when enable_cilium_dataplane is true. null (default): Azure CNI Node Subnet, where pods take IPs of the AKS subnet. Leave it null on a cluster that already exists: AKS cannot move it to Overlay in the same update as the data plane, and not at all while a network policy engine is on. Must not overlap address_space, the AKS service CIDR (10.0.0.0/16 by default), or any network routed to the VNet. Setting or changing it later replaces the cluster."
  type        = string
  default     = null

  validation {
    condition     = var.cilium_pod_cidr == null || can(cidrnetmask(var.cilium_pod_cidr))
    error_message = "cilium_pod_cidr must be null or an IPv4 CIDR."
  }
}

variable "enable_agent_sandbox" {
  description = "Provision the Azure side of the on-prem agent-service sandbox: a dedicated Pod Sandboxing (Kata) node pool, handed to the platform stage in platform_config.agent_sandbox. Requires enable_cilium_dataplane. Turn on the platform stage's enable_agent_sandbox as well."
  type        = bool
  default     = false
}

variable "agent_sandbox_node_pool_vm_size" {
  description = "VM size of the sandbox node pool. Pod Sandboxing needs a generation 2 x86-64 size with nested virtualization (for example Dsv5); Arm64 is not supported. Each Kata pod VM takes its full memory limit plus the RuntimeClass overhead from the node."
  type        = string
  default     = "Standard_D8s_v5"
}

variable "agent_sandbox_node_pool_min_count" {
  description = "Minimum nodes in the sandbox pool. Keep at least 1 so the warm pool has a node to run on."
  type        = number
  default     = 1
}

variable "agent_sandbox_node_pool_max_count" {
  description = "Maximum nodes in the sandbox pool."
  type        = number
  default     = 3
}

variable "agent_sandbox_node_pool_os_disk_size_gb" {
  description = "OS disk size of the sandbox nodes. The sandbox pods' emptyDirs (ephemeral storage) live on it."
  type        = number
  default     = 256
}
