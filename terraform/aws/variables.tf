variable "region" {
  description = "AWS region where resources will be created."
  type        = string
  default     = "us-east-1"
}

variable "cluster_name" {
  description = "Name of the EKS cluster and prefix for related resources."
  type        = string
  default     = "reducto-ai"
}

variable "tags" {
  description = "Tags applied to AWS resources. Use this for organization-required cost, environment, and ownership tags."
  type        = map(string)
  default     = {}
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.125.0.0/16"
}

variable "private_subnets" {
  description = "Private subnet CIDRs. Leave empty to auto-compute from vpc_cidr."
  type        = list(string)
  default     = []
}

variable "public_subnets" {
  description = "Public subnet CIDRs. Leave empty to auto-compute from vpc_cidr."
  type        = list(string)
  default     = []
}

variable "cluster_endpoint_public_access" {
  description = "Enable public access to the EKS cluster API endpoint. Set true together with a restricted cluster_endpoint_public_access_cidrs list when bootstrap access from outside the VPC is required."
  type        = bool
  default     = false
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "CIDRs allowed to reach the public EKS API endpoint when cluster_endpoint_public_access is enabled."
  type        = list(string)
  default     = []
}

variable "system_node_ami_release_version" {
  description = "Optional EKS-optimized AMI release version for the system managed node group (e.g. 1.35.0-20260129). Leave null to use the pinned release in eks.tf."
  type        = string
  default     = null
  nullable    = true
}

#
# RDS
#
variable "db_instance_class" {
  description = "Instance class for the Reducto Postgres database."
  type        = string
  default     = "db.t4g.medium"
}

variable "db_multi_az" {
  description = "Enable Multi-AZ on the RDS instance."
  type        = bool
  default     = true
}

variable "db_deletion_protection" {
  description = "Enable RDS deletion protection."
  type        = bool
  default     = true
}

variable "db_username" {
  description = "Postgres DB username."
  type        = string
  default     = "reducto"
}

variable "rds_proxy_security_group_name" {
  description = "Optional explicit RDS Proxy security-group name. Leave null for the cluster-prefixed default; set to rds_proxy only while adopting legacy AWS state to avoid replacement."
  type        = string
  default     = null
  nullable    = true
}

#
# Managed Redis-compatible queue/cache
#
variable "enable_elasticache" {
  description = "Provision a private, TLS-enabled Amazon ElastiCache for Valkey replication group and wire Reducto to it. Opt in when using the new Reducto architecture or another Redis-backed feature."
  type        = bool
  default     = false
}

variable "elasticache_engine_version" {
  description = "Valkey engine version for the ElastiCache replication group."
  type        = string
  default     = "8.2"
}

variable "elasticache_node_type" {
  description = "Node type for the ElastiCache replication group."
  type        = string
  default     = "cache.t4g.small"
}

variable "elasticache_replica_count" {
  description = "Number of ElastiCache read replicas; set to at least one for automatic failover and Multi-AZ."
  type        = number
  default     = 1

  validation {
    condition     = var.elasticache_replica_count >= 0 && var.elasticache_replica_count <= 5 && floor(var.elasticache_replica_count) == var.elasticache_replica_count
    error_message = "elasticache_replica_count must be a whole number between 0 and 5."
  }
}

variable "elasticache_port" {
  description = "Port used by the ElastiCache replication group."
  type        = number
  default     = 6379

  validation {
    condition     = var.elasticache_port >= 1 && var.elasticache_port <= 65535
    error_message = "elasticache_port must be between 1 and 65535."
  }
}

variable "elasticache_snapshot_retention_limit" {
  description = "Number of days ElastiCache snapshots are retained; set to zero to disable automatic snapshots."
  type        = number
  default     = 7

  validation {
    condition     = var.elasticache_snapshot_retention_limit >= 0 && var.elasticache_snapshot_retention_limit <= 35
    error_message = "elasticache_snapshot_retention_limit must be between 0 and 35."
  }
}

variable "elasticache_apply_immediately" {
  description = "Apply ElastiCache changes immediately instead of waiting for the maintenance window."
  type        = bool
  default     = false
}

#
# Reducto chart
#
variable "enable_reducto" {
  description = "Whether to deploy the Reducto application via Helm."
  type        = bool
  default     = true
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

variable "reducto_helm_chart_version" {
  description = "Reducto Helm chart version. Leave null to use the pinned version in helm/reducto-values/CHART_VERSION (the version CI renders against)."
  type        = string
  default     = null
}

variable "reducto_helm_chart" {
  description = "OCI path to the Reducto Helm chart."
  type        = string
  default     = "oci://registry.reducto.ai/reducto-api/reducto"
}

variable "reducto_extra_values_files" {
  description = "Paths to additional Helm values files layered last, after the shared and AWS overlays. Use this for deployment-specific workload settings such as the new Reducto architecture."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for values_path in var.reducto_extra_values_files : can(file(values_path))])
    error_message = "Every reducto_extra_values_files entry must be a readable file path."
  }
}

variable "reducto_host" {
  description = "Hostname for the Reducto ingress (e.g. reducto.mydomain.com)."
  type        = string
}

#
# Image override (air-gapped / private mirror / direct-ECR pulls). Empty uses
# the chart default (proxy.reducto.ai). Image-pull-secret wiring is left to the
# operator (e.g. attach to the ServiceAccount).
#
variable "image_repository_override" {
  description = "Override the Reducto app image repository. Empty uses the chart default."
  type        = string
  default     = ""
}

variable "image_tag_override" {
  description = "Image tag used with image_repository_override (e.g. v1.10.8)."
  type        = string
  default     = ""
}

variable "image_pull_secret_name" {
  description = "Name of a pre-existing image-pull Secret to attach to pods via image.pullSecretName. Empty => none."
  type        = string
  default     = ""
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
  description = "Install ingress-nginx (provisions an external NLB). Set false for clusters reached via port-forward or an upstream LB; the Reducto chart's Ingress is skipped too when this is false."
  type        = bool
  default     = true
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

variable "datadog_site" {
  description = "Datadog site."
  type        = string
  default     = "us3.datadoghq.com"
}

variable "datadog_api_key" {
  description = "Datadog API key. Leave empty to skip the Datadog install."
  type        = string
  sensitive   = true
  default     = ""
}

#
# GPU / vLLM
#
variable "enable_nvidia_device_plugin" {
  description = "Install the NVIDIA device plugin for GPU workloads."
  type        = bool
  default     = false
}

variable "enable_gpu_managed_node_group" {
  description = "Create the EKS GPU-backed managed node group (system_gpu)."
  type        = bool
  default     = false
}

variable "enable_vllm_stack" {
  description = "Deploy the vLLM production stack into the cluster."
  type        = bool
  default     = false
}

variable "vllm_stack_hf_token" {
  description = "Hugging Face token used by the vLLM stack."
  type        = string
  sensitive   = true
  default     = ""
}

#
# OpenTelemetry Collector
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

#
# Agent-service sandbox (off by default). See agent-sandbox.tf and
# docs/install/aws.md#agent-service-sandbox-optional.
#
variable "enable_agent_sandbox" {
  description = "Install the on-prem agent-service sandbox: the gVisor RuntimeClass, a dedicated tainted sandbox node pool booting sandbox_ami_id, VPC CNI NetworkPolicy enforcement, the agent-sandbox controller with a zero-egress sandbox namespace (terraform/shared/agent-sandbox), and the cluster-derived chart values. Turning the agent service on stays in a values file (reducto_extra_values_files). Turning this on enforces every NetworkPolicy in the cluster, not only the sandbox ones."
  type        = bool
  default     = false

  validation {
    condition     = !var.enable_agent_sandbox || var.sandbox_ami_id != ""
    error_message = "enable_agent_sandbox requires sandbox_ami_id: sandbox nodes boot from an AMI with gVisor (runsc) baked in; nothing is downloaded at node boot."
  }
}

variable "agent_sandbox_namespace" {
  description = "Namespace of the sandbox pods (chart agentService.sandboxProviders.k8sAgentSandbox.namespace). Created with the restricted Pod Security Standard and a deny-all NetworkPolicy with no egress, and excluded from the Reducto IRSA role trust."
  type        = string
  default     = "reducto-agent-sandbox"

  # The deny-all would cut the API, workers, and agent service off.
  validation {
    condition     = var.agent_sandbox_namespace != "reducto"
    error_message = "agent_sandbox_namespace must not be the Reducto release namespace (reducto): it gets a deny-all NetworkPolicy with no egress."
  }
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

variable "sandbox_ami_id" {
  description = "AMI of the sandbox nodes: an AL2023 EKS-optimized image (nodeadm bootstrap) for the cluster's Kubernetes version with runsc and containerd-shim-runsc-v1 baked in at sandbox_runsc_path. Required when enable_agent_sandbox is true. An AMI shared from another account must allow this account to launch it; see the KMS note in docs/install/aws.md."
  type        = string
  default     = ""

  validation {
    condition     = var.sandbox_ami_id == "" || can(regex("^ami-[0-9a-f]{8,17}$", var.sandbox_ami_id))
    error_message = "sandbox_ami_id must look like ami-0123456789abcdef0."
  }
}

variable "sandbox_ami_kms_key_arn" {
  description = "ARN of the KMS key that encrypts sandbox_ami_id. Needed only with sandbox_node_provisioner = managed_node_group and an AMI owned by another account: Terraform grants the key to the EC2 Auto Scaling service-linked role, which launches the nodes. Reducto gives it with the AMI ID. Karpenter needs no key ARN."
  type        = string
  default     = null

  validation {
    condition     = var.sandbox_ami_kms_key_arn == null || can(regex("^arn:aws[a-z-]*:kms:[a-z0-9-]+:[0-9]{12}:key/[A-Za-z0-9-]+$", var.sandbox_ami_kms_key_arn))
    error_message = "sandbox_ami_kms_key_arn must be a KMS key ARN, such as arn:aws:kms:us-east-1:111122223333:key/mrk-0123456789abcdef0123456789abcdef."
  }
}

variable "sandbox_node_termination_grace_period" {
  description = "How long Karpenter waits for the pods of a sandbox node it is replacing (a new sandbox_ami_id, or a deleted node) before it removes the node anyway. Sessions still running then are cut off, so keep it above the longest session: the chart's deep_extract deadline is 4h. Karpenter only; it applies to nodes created after the change."
  type        = string
  default     = "4h30m"

  validation {
    condition     = can(regex("^([0-9]+h)?([0-9]+m)?([0-9]+s)?$", var.sandbox_node_termination_grace_period)) && var.sandbox_node_termination_grace_period != ""
    error_message = "sandbox_node_termination_grace_period must be a duration such as 4h30m, 90m or 3600s."
  }
}

variable "sandbox_runsc_path" {
  description = "Path of the runsc binary in sandbox_ami_id. The nodeadm NodeConfig registers it as the containerd runsc runtime (containerd-shim-runsc-v1 must be on containerd's PATH in the same image)."
  type        = string
  default     = "/usr/local/bin/runsc"

  validation {
    condition     = startswith(var.sandbox_runsc_path, "/")
    error_message = "sandbox_runsc_path must be an absolute path."
  }
}

variable "sandbox_node_provisioner" {
  description = "How the sandbox nodes are provisioned: karpenter (a reducto-sandbox NodePool and EC2NodeClass) or managed_node_group (an EKS managed node group named sandbox, sized by sandbox_managed_node_group). Both boot sandbox_ami_id with the label node-type=reducto-sandbox and the taint reducto.ai/sandbox=true:NoSchedule. Changing it replaces the sandbox nodes: remove the agent service from the release first (docs/install/aws.md)."
  type        = string
  default     = "karpenter"

  validation {
    condition     = contains(["karpenter", "managed_node_group"], var.sandbox_node_provisioner)
    error_message = "sandbox_node_provisioner must be karpenter or managed_node_group."
  }
}

variable "sandbox_managed_node_group" {
  description = "Sizing of the sandbox EKS managed node group (only with sandbox_node_provisioner = managed_node_group). On-demand only. The group has a fixed size: it starts with desired_size nodes and nothing in this root scales it, so size it for the warm pool plus the sessions you expect. Terraform ignores a later change of desired_size; resize with aws eks update-nodegroup-config, within min_size and max_size."
  type = object({
    instance_types = optional(list(string), ["m7i.xlarge", "m7i.2xlarge"])
    min_size       = optional(number, 0)
    max_size       = optional(number, 10)
    desired_size   = optional(number, 1)
    disk_size_gb   = optional(number, 150)
  })
  default = {}
}

variable "enable_sandbox_node_firewall" {
  description = "Add the sandbox-node-firewall systemd unit to the sandbox nodes' user data: drop new connections from pod veths (eni*) to the node's own addresses. NetworkPolicy on EKS does not filter a pod's traffic to its own node, so without it a sandbox pod can reach the node's host-network ports (kubelet, sshd, kube-proxy, aws-node). It also blocks every other node-local endpoint for pods on these nodes (EKS Pod Identity, NodeLocal DNSCache, agents at status.hostIP). Changing it replaces the sandbox nodes."
  type        = bool
  default     = true
}
