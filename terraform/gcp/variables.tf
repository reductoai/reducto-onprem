#
# Project & region
#
variable "project_id" {
  description = "GCP project where infrastructure is created."
  type        = string
}

# https://registry.terraform.io/providers/hashicorp/google/latest/docs/guides/provider_reference#quota-management-configuration
variable "billing_project_id" {
  description = "Billing project for user-project-override. Defaults to project_id."
  type        = string
  default     = ""
}

variable "region" {
  description = "GCP region."
  type        = string
  default     = "us-west1"
}

#
# Networking
#
variable "network_name" {
  description = "VPC network name."
  type        = string
  default     = "reducto-network"
}

variable "subnet_name" {
  description = "Primary subnet name."
  type        = string
  default     = "reducto-subnet"
}

variable "router_name" {
  description = "Cloud Router name used for NAT."
  type        = string
  default     = "reducto-nat-router"
}

variable "subnet_cidr" {
  description = "CIDR block for the primary subnet."
  type        = string
  default     = "10.127.0.0/16"
}

# https://cloud.google.com/load-balancing/docs/proxy-only-subnets
variable "regional_proxy_subnet_cidr" {
  description = "CIDR block for the regional proxy subnet (internal load balancing)."
  type        = string
  default     = "10.129.0.0/16"
}

variable "regional_proxy_subnet_name" {
  description = "Regional proxy subnet name."
  type        = string
  default     = "reducto-regional-proxy"
}

variable "pods_cidr_name" {
  description = "Name of the pods CIDR range."
  type        = string
  default     = "reducto-pods-range"
}

variable "pods_cidr" {
  description = "Pods CIDR block."
  type        = string
  default     = "10.131.0.0/16"
}

variable "services_cidr_name" {
  description = "Name of the services CIDR range."
  type        = string
  default     = "reducto-services-range"
}

variable "services_cidr" {
  description = "Services CIDR block."
  type        = string
  default     = "10.133.0.0/16"
}

#
# Project APIs
#
variable "enable_apis" {
  description = "GCP services to enable on the project."
  type        = list(string)
  default = [
    "aiplatform.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "compute.googleapis.com",
    "container.googleapis.com",
    "iam.googleapis.com",
    "sqladmin.googleapis.com",
    "servicenetworking.googleapis.com",
    "storage.googleapis.com",
    "apikeys.googleapis.com",
    "vision.googleapis.com",
    "redis.googleapis.com",
    "serviceusage.googleapis.com",
  ]
}

#
# GKE cluster
#
variable "cluster_name" {
  description = "Name of the GKE cluster."
  type        = string
  default     = "reducto-cluster"
}

variable "kubernetes_version" {
  description = "GKE control-plane Kubernetes version. Keep latest to preserve the legacy root's current behavior; pin the live version during migration and for reproducible fresh installs."
  type        = string
  default     = "latest"
}

variable "control_plane_allowed_cidrs" {
  description = "CIDRs allowed to reach the public GKE control plane endpoint. The VPC, pod, and service CIDRs remain authorized for in-network access."
  type        = list(string)
  default     = []
}

variable "deletion_protection" {
  description = "Enable deletion protection on cluster + database."
  type        = bool
  default     = true
}

variable "primary_machine_type" {
  description = "Machine type for the primary node pool."
  type        = string
  default     = "c2d-highcpu-8"
}

variable "secondary_machine_type" {
  description = "Machine type for the secondary node pool."
  type        = string
  default     = "c2d-highcpu-16"
}

variable "extra_node_pools" {
  description = "Additional node pools to pass through to the GKE module."
  type        = list(map(any))
  default     = []
}

variable "enable_dataplane_v2" {
  description = "Create the cluster with GKE Dataplane V2 (datapath_provider = ADVANCED_DATAPATH), which enforces NetworkPolicy. Required by enable_agent_sandbox. GKE can set the datapath only at cluster creation: turning this on for an existing cluster that runs the legacy datapath REPLACES the cluster (deletion_protection, on by default, makes that apply fail instead). Set it on fresh installs that may run the agent service."
  type        = bool
  default     = false
}

#
# Agent-service sandbox (optional)
#
variable "enable_agent_sandbox" {
  description = "Install the on-prem agent-service sandbox: a GKE Sandbox (gVisor) node pool on its own pod range, a VPC firewall deny for that range, the agent-sandbox controller with its namespace, deny-all and admission policies (terraform/shared/agent-sandbox), and the cluster part of the chart's agentService.sandboxProviders.k8sAgentSandbox values. Requires enable_dataplane_v2. The application settings that turn the agent service on are a values file (docs/install/gcp.md, \"Agent-service sandbox\")."
  type        = bool
  default     = false
}

variable "agent_sandbox_machine_type" {
  description = "Machine type of the agent sandbox nodes. GKE Sandbox needs a COS image and does not support shared-core types (e2-micro, e2-small, e2-medium)."
  type        = string
  default     = "n2-standard-8"

  validation {
    condition     = !contains(["e2-micro", "e2-small", "e2-medium", "f1-micro", "g1-small"], var.agent_sandbox_machine_type)
    error_message = "GKE Sandbox does not support shared-core machine types."
  }
}

variable "agent_sandbox_disk_size_gb" {
  description = "Boot disk size of each agent sandbox node. Size it for (pods per node x the chart's sandbox ephemeral-storage limit, 10Gi by default) plus about 20Gi of images and logs."
  type        = number
  default     = 200
}

variable "agent_sandbox_disk_type" {
  description = "Boot disk type of the agent sandbox nodes."
  type        = string
  default     = "pd-balanced"
}

variable "agent_sandbox_min_node_count" {
  description = "Minimum agent sandbox nodes per zone (cluster autoscaler). The cluster is regional, so the pool has this many nodes in each of its zones. Keep it at 1 or more so the warm pool has somewhere to run."
  type        = number
  default     = 1

  validation {
    condition     = var.agent_sandbox_min_node_count >= 0 && floor(var.agent_sandbox_min_node_count) == var.agent_sandbox_min_node_count
    error_message = "agent_sandbox_min_node_count must be a whole number >= 0."
  }
}

variable "agent_sandbox_max_node_count" {
  description = "Maximum agent sandbox nodes per zone (cluster autoscaler). Must be >= agent_sandbox_min_node_count."
  type        = number
  default     = 3

  validation {
    condition     = var.agent_sandbox_max_node_count >= 1 && floor(var.agent_sandbox_max_node_count) == var.agent_sandbox_max_node_count
    error_message = "agent_sandbox_max_node_count must be a whole number >= 1."
  }
}

variable "agent_sandbox_pods_cidr_name" {
  description = "Name of the secondary range on the primary subnet that holds the agent sandbox pod IPs. Only the sandbox pool uses it, so the VPC firewall can name sandbox pods by source range."
  type        = string
  default     = "reducto-sandbox-pods-range"
}

variable "agent_sandbox_pods_cidr" {
  description = "CIDR of the agent sandbox pod range. Must not overlap the subnet, pod, service, or proxy ranges. Each node takes a /27 at the cluster's 20 pods per node, so a /20 holds 128 sandbox nodes. Immutable on the node pool."
  type        = string
  default     = "10.135.0.0/20"

  validation {
    condition     = can(cidrhost(var.agent_sandbox_pods_cidr, 0))
    error_message = "agent_sandbox_pods_cidr must be a CIDR block, such as 10.135.0.0/20."
  }
}

variable "agent_sandbox_keep_pods_range" {
  description = "Keep the agent sandbox pod range on the subnet while enable_agent_sandbox is false. Set it to true in the apply that turns the sandbox off: GCP refuses to remove a secondary range that a node pool still uses, and Terraform cannot order that removal after the pool. Remove it in a later apply to drop the range, or leave it: an unused range costs nothing."
  type        = bool
  default     = false
}

variable "agent_sandbox_firewall_logging" {
  description = "Log matches of the VPC firewall rule that denies the sandbox pod range. A sandbox has no egress, so any match is an escape attempt worth seeing."
  type        = bool
  default     = true
}

variable "agent_sandbox_allow_pool_dns" {
  description = "Let the sandbox pod range reach port 53 in the cluster pod range (pods_cidr), above the VPC deny rule. The sandbox pool's DaemonSet pods (the GMP collector, a pod-network monitoring agent) share that range and need kube-dns. The sandbox pods themselves stay cut off by the NetworkPolicy deny-all. false: the full VPC deny, and those DaemonSet pods cannot resolve names."
  type        = bool
  default     = true
}

variable "agent_sandbox_node_service_account_name" {
  description = "account_id of the dedicated Google service account of the agent sandbox nodes (6-30 characters). Null: reducto-sandbox-<hash of project, region and cluster name>, so two clusters in one project do not share or fight over one account."
  type        = string
  default     = null
  nullable    = true

  validation {
    condition     = var.agent_sandbox_node_service_account_name == null || can(regex("^[a-z]([-a-z0-9]{4,28}[a-z0-9])$", var.agent_sandbox_node_service_account_name))
    error_message = "agent_sandbox_node_service_account_name must be 6-30 lowercase letters, digits, or hyphens, starting with a letter."
  }
}

variable "agent_sandbox_node_service_account_roles" {
  description = "Project roles of the agent sandbox node service account in addition to roles/container.defaultNodeServiceAccount. roles/artifactregistry.reader lets the nodes pull the -agent-sandbox image from Artifact Registry in this project; drop it when the image comes from another registry through an image pull secret."
  type        = list(string)
  default     = ["roles/artifactregistry.reader"]
}

variable "agent_sandbox_namespace" {
  description = "Namespace of the sandbox pods (chart agentService.sandboxProviders.k8sAgentSandbox.namespace). Terraform creates it with the restricted Pod Security Standard and a deny-all NetworkPolicy. Must not be the Reducto release namespace."
  type        = string
  default     = "reducto-agent-sandbox"
}

variable "agent_sandbox_warm_pool_size" {
  description = "Idle sandbox pods kept ready for agent-service sessions (chart agentService.sandboxProviders.k8sAgentSandbox.warmPools.pi.size). Keep it above 0: a session on an empty pool waits for a cold pod, and the agent service's on-prem warm-up gate needs a pool to wait for."
  type        = number
  default     = 2

  validation {
    condition     = var.agent_sandbox_warm_pool_size >= 1 && floor(var.agent_sandbox_warm_pool_size) == var.agent_sandbox_warm_pool_size
    error_message = "agent_sandbox_warm_pool_size must be a whole number >= 1."
  }
}

#
# Database
#
variable "db_availability_type" {
  description = "Availability type for the Cloud SQL instance."
  type        = string
  default     = "REGIONAL"
}

variable "db_tier" {
  description = "Cloud SQL tier."
  type        = string
  default     = "db-custom-4-8192"
}

variable "database_password" {
  description = "Existing Cloud SQL application password to preserve during legacy migration. Null generates a sensitive password for a fresh deployment."
  type        = string
  default     = null
  nullable    = true
  sensitive   = true
}

#
# Managed Redis (optional)
#
variable "enable_managed_redis" {
  description = "Provision a private, authenticated, TLS-enabled Memorystore for Redis instance and wire Reducto to it. Opt in when using the new Reducto architecture or another Redis-backed feature."
  type        = bool
  default     = false
}

variable "mount_managed_redis_ca" {
  description = "Override whether Memorystore's private CA bundle is mounted into Reducto, letting the application verify the instance's certificate chain and hostname. Leave null to follow the pinned chart: the mount enables itself once the pin moves to a release supporting redis.tls.*, and stays off for releases known to ignore those values. Set false to keep an instance provisioned without the application consuming it."
  type        = bool
  default     = null
  nullable    = true
}

variable "managed_redis_tier" {
  description = "Memorystore service tier. STANDARD_HA is recommended for production; use BASIC only for disposable environments."
  type        = string
  default     = "STANDARD_HA"

  validation {
    condition     = contains(["BASIC", "STANDARD_HA"], var.managed_redis_tier)
    error_message = "managed_redis_tier must be BASIC or STANDARD_HA."
  }
}

variable "managed_redis_memory_size_gb" {
  description = "Memory capacity of the Memorystore instance in GiB."
  type        = number
  default     = 5

  validation {
    condition     = var.managed_redis_memory_size_gb >= 1 && floor(var.managed_redis_memory_size_gb) == var.managed_redis_memory_size_gb
    error_message = "managed_redis_memory_size_gb must be a positive whole number."
  }
}

variable "managed_redis_version" {
  description = "Memorystore Redis version."
  type        = string
  default     = "REDIS_7_2"
}

#
# Object storage
#
variable "bucket_name_prefix" {
  description = "Prefix used for the private GCS bucket name."
  type        = string
  default     = "reducto"
}

#
# Service account
#
variable "reducto_service_account_name" {
  description = "Name of the GCP service account that Reducto workloads use."
  type        = string
  default     = "reducto-sa"
}

#
# Reducto Helm chart
#
variable "reducto_host" {
  description = "Hostname for the Reducto ingress."
  type        = string
}

variable "reducto_helm_chart_oci" {
  description = "OCI path of the Reducto Helm chart."
  type        = string
  default     = "oci://registry.reducto.ai/reducto-api/reducto"
}

variable "reducto_extra_values_files" {
  description = "Paths to additional Helm values files layered last, after the shared and GCP overlays. Use this for deployment-specific workload settings such as the new Reducto architecture."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for values_path in var.reducto_extra_values_files : can(file(values_path))])
    error_message = "Every reducto_extra_values_files entry must be a readable file path."
  }
}

variable "reducto_helm_chart_version" {
  description = "Reducto Helm chart version. Leave null to use the pinned version in helm/reducto-values/CHART_VERSION (the version CI renders against)."
  type        = string
  default     = null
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
  description = "When true, set SKIP_AUTH=true on Reducto pods so requests don't require a Bearer token. Use only for fully network-isolated deployments where access is enforced upstream. Default false; customers are expected to use hosted studio / Replicated-licensed keys."
  type        = bool
  default     = false
}

#
# Datadog (optional)
#
variable "datadog_api_key" {
  description = "Datadog API key. Leave empty to skip the Datadog install."
  type        = string
  sensitive   = true
  default     = ""
}

variable "datadog_site" {
  description = "Datadog site."
  type        = string
  default     = "us3.datadoghq.com"
}

#
# Cert-manager + ingress
#
variable "cloudflare_api_token" {
  description = "Cloudflare API token for the cert-manager DNS01 solver. Required when enable_cert_manager is true."
  type        = string
  sensitive   = true
  default     = ""
}

variable "enable_ingress_nginx" {
  description = "Install the community ingress-nginx controller and GKE internal L4 load balancer. Disabled by default so GCP uses managed gce-internal ingress; enable only when the nginx controller is intentional."
  type        = bool
  default     = false
}

variable "enable_cert_manager" {
  description = "Install cert-manager with a Cloudflare DNS01 ClusterIssuer. Requires cloudflare_api_token. Disabled by default; when disabled, ingress TLS is disabled and no Cloudflare resources are created."
  type        = bool
  default     = false
}

#
# Prometheus / Alertmanager
#
variable "enable_prometheus" {
  description = "Install kube-prometheus-stack + Alertmanager."
  type        = bool
  default     = true
}

variable "slack_webhook_url" {
  description = "Optional Slack webhook URL for Alertmanager. Leave empty to retain Prometheus without Slack delivery."
  type        = string
  sensitive   = true
  default     = ""
}

#
# OpenTelemetry collector (optional)
#
variable "enable_otel_collector" {
  description = "Deploy the OpenTelemetry collector."
  type        = bool
  default     = false
}

variable "otel_host" {
  description = "FQDN for the OpenTelemetry collector ingress."
  type        = string
  default     = ""
}

variable "otel_auth_token" {
  description = "Auth token used by the OpenTelemetry collector ingress."
  type        = string
  sensitive   = true
  default     = ""
}

variable "otel_datadog_api_key" {
  description = "Datadog API key used by the OpenTelemetry collector Datadog exporter."
  type        = string
  sensitive   = true
  default     = "admin"
}

#
# GPU + vLLM (optional)
#
variable "enable_gpu_node_pool" {
  description = "Add a GPU-backed GKE node pool."
  type        = bool
  default     = false
}

variable "gpu_machine_type" {
  description = "Machine type for the GPU node pool. Defaults to g2-standard-12 (NVIDIA L4). Use a3-highgpu-8g for H100."
  type        = string
  default     = "g2-standard-12"
}

variable "gpu_accelerator_type" {
  description = "GPU accelerator type. Defaults to nvidia-l4. Use nvidia-h100-80gb for vLLM."
  type        = string
  default     = "nvidia-l4"
}

variable "gpu_accelerator_count" {
  description = "Number of GPUs per node."
  type        = number
  default     = 1
}

variable "gpu_arch" {
  description = "Label value applied to the GPU node pool as gpu_arch=. vLLM model specs select on this label."
  type        = string
  default     = "NVIDIAL4"
}

variable "enable_nvidia_device_plugin" {
  description = "Install the NVIDIA device plugin DaemonSet."
  type        = bool
  default     = false
}

variable "enable_vllm_stack" {
  description = "Deploy the vLLM production stack. Requires enable_gpu_node_pool with H100 nodes."
  type        = bool
  default     = false
}

variable "vllm_stack_hf_token" {
  description = "Hugging Face token used by vLLM for model access."
  type        = string
  sensitive   = true
  default     = ""
}

#
# Helm
#
variable "helm_release_timeout" {
  description = "Timeout in seconds for Helm releases."
  type        = number
  default     = 900
}
