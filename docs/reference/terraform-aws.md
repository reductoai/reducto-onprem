# Terraform reference: `terraform/aws/`

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.27, < 7 |
| <a name="requirement_helm"></a> [helm](#requirement\_helm) | ~> 3.0 |
| <a name="requirement_kubectl"></a> [kubectl](#requirement\_kubectl) | ~> 2.4 |
| <a name="requirement_kubernetes"></a> [kubernetes](#requirement\_kubernetes) | ~> 3.0 |
| <a name="requirement_null"></a> [null](#requirement\_null) | ~> 3.2 |
| <a name="requirement_random"></a> [random](#requirement\_random) | ~> 3.6 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | 6.54.0 |
| <a name="provider_helm"></a> [helm](#provider\_helm) | 3.2.0 |
| <a name="provider_kubectl"></a> [kubectl](#provider\_kubectl) | 2.4.1 |
| <a name="provider_kubernetes"></a> [kubernetes](#provider\_kubernetes) | 3.2.1 |
| <a name="provider_random"></a> [random](#provider\_random) | 3.9.0 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_addon_datadog"></a> [addon\_datadog](#module\_addon\_datadog) | ../shared/addon-datadog | n/a |
| <a name="module_addon_keda"></a> [addon\_keda](#module\_addon\_keda) | ../shared/addon-keda | n/a |
| <a name="module_agent_sandbox"></a> [agent\_sandbox](#module\_agent\_sandbox) | ../shared/agent-sandbox | n/a |
| <a name="module_ebs_csi_irsa_role"></a> [ebs\_csi\_irsa\_role](#module\_ebs\_csi\_irsa\_role) | terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts | v6.4.0 |
| <a name="module_eks"></a> [eks](#module\_eks) | terraform-aws-modules/eks/aws | 21.15.1 |
| <a name="module_karpenter"></a> [karpenter](#module\_karpenter) | terraform-aws-modules/eks/aws//modules/karpenter | 21.12.0 |
| <a name="module_load_balancer_controller_irsa_role"></a> [load\_balancer\_controller\_irsa\_role](#module\_load\_balancer\_controller\_irsa\_role) | terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts | v6.4.0 |
| <a name="module_rds"></a> [rds](#module\_rds) | terraform-aws-modules/rds/aws | 7.1.0 |
| <a name="module_rds_proxy"></a> [rds\_proxy](#module\_rds\_proxy) | terraform-aws-modules/rds-proxy/aws | 4.2.1 |
| <a name="module_rds_proxy_sg"></a> [rds\_proxy\_sg](#module\_rds\_proxy\_sg) | terraform-aws-modules/security-group/aws | 5.2.0 |
| <a name="module_rds_sg"></a> [rds\_sg](#module\_rds\_sg) | terraform-aws-modules/security-group/aws | 5.2.0 |
| <a name="module_reducto"></a> [reducto](#module\_reducto) | ../shared/reducto-release | n/a |
| <a name="module_vpc"></a> [vpc](#module\_vpc) | terraform-aws-modules/vpc/aws | 6.6.0 |
| <a name="module_vpc_cni_irsa_role"></a> [vpc\_cni\_irsa\_role](#module\_vpc\_cni\_irsa\_role) | terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts | v6.4.0 |

## Resources

| Name | Type |
|------|------|
| [aws_db_subnet_group.default](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/db_subnet_group) | resource |
| [aws_eks_access_entry.sandbox_node](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_access_entry) | resource |
| [aws_elasticache_parameter_group.reducto](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/elasticache_parameter_group) | resource |
| [aws_elasticache_replication_group.reducto](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/elasticache_replication_group) | resource |
| [aws_elasticache_subnet_group.reducto](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/elasticache_subnet_group) | resource |
| [aws_iam_role.rds_enhanced_monitoring](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role.reducto](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role.sandbox_node](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.karpenter_sandbox_ami_kms](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.karpenter_sandbox_pass_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.reducto](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy_attachment.rds_enhanced_monitoring](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_iam_role_policy_attachment.sandbox_node](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_s3_bucket.reducto_storage](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_lifecycle_configuration.reducto_storage_lifecycle](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_lifecycle_configuration) | resource |
| [aws_s3_bucket_public_access_block.reducto_storage_public_access_block](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) | resource |
| [aws_secretsmanager_secret.superuser](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret) | resource |
| [aws_secretsmanager_secret_version.superuser](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret_version) | resource |
| [aws_security_group.reducto_elasticache](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_security_group_rule.allow_all_cluster_and_nodes_traffic](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group_rule) | resource |
| [aws_security_group_rule.allow_all_cluster_and_nodes_traffic_ingress](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group_rule) | resource |
| [aws_security_group_rule.allow_all_intra_node_traffic](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group_rule) | resource |
| [aws_security_group_rule.allow_eks_cluster_access_from_vpc](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group_rule) | resource |
| [aws_security_group_rule.webhook_admission_inbound](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group_rule) | resource |
| [aws_security_group_rule.webhook_admission_outbound](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group_rule) | resource |
| [helm_release.aws_load_balancer_controller](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.cert_manager](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.ingress_nginx](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.karpenter](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.karpenter_crd](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.kube_prometheus_stack](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.nvidia_device_plugin](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.opentelemetry_collector](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.prometheus_crds](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.telegraf](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.vllm_stack](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [kubectl_manifest.cloudflare_api_secret](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.cluster_issuer](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.cluster_issuer_staging](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.cluster_manifests](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.gvisor_runtime_class](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.karpenter_node_class](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.karpenter_node_pool](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.karpenter_sandbox_node_class](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.karpenter_sandbox_node_pool](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.monitoring_ns](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.otel_auth_secret](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.otel_datadog_secret](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.prometheus_rules](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.telegraf_secret](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.telegraf_service_monitor](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubernetes_secret_v1.hf_token](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/secret_v1) | resource |
| [random_password.db_password](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [random_password.elasticache_auth_token](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [random_string.secret_suffix](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/string) | resource |
| [terraform_data.sandbox_ami_autoscaling_grant](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [aws_ami.sandbox](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ami) | data source |
| [aws_availability_zones.available](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/availability_zones) | data source |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.rds_enhanced_monitoring](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.reducto](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |
| [kubectl_filename_list.cluster_manifests](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/data-sources/filename_list) | data source |
| [kubectl_filename_list.prometheus_rules](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/data-sources/filename_list) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_agent_sandbox_namespace"></a> [agent\_sandbox\_namespace](#input\_agent\_sandbox\_namespace) | Namespace of the sandbox pods (chart agentService.sandboxProviders.k8sAgentSandbox.namespace). Created with the restricted Pod Security Standard and a deny-all NetworkPolicy with no egress, and excluded from the Reducto IRSA role trust. | `string` | `"reducto-agent-sandbox"` | no |
| <a name="input_agent_sandbox_warm_pool_size"></a> [agent\_sandbox\_warm\_pool\_size](#input\_agent\_sandbox\_warm\_pool\_size) | Idle sandbox pods kept ready for agent-service sessions (chart agentService.sandboxProviders.k8sAgentSandbox.warmPools.pi.size). Keep it above 0: a session on an empty pool waits for a cold pod, and the agent service's on-prem warm-up gate needs a pool to wait for. | `number` | `2` | no |
| <a name="input_cloudflare_api_token"></a> [cloudflare\_api\_token](#input\_cloudflare\_api\_token) | Cloudflare API token for the cert-manager DNS01 solver. Required when enable\_cert\_manager is true. | `string` | `""` | no |
| <a name="input_cluster_endpoint_public_access"></a> [cluster\_endpoint\_public\_access](#input\_cluster\_endpoint\_public\_access) | Enable public access to the EKS cluster API endpoint. Set true together with a restricted cluster\_endpoint\_public\_access\_cidrs list when bootstrap access from outside the VPC is required. | `bool` | `false` | no |
| <a name="input_cluster_endpoint_public_access_cidrs"></a> [cluster\_endpoint\_public\_access\_cidrs](#input\_cluster\_endpoint\_public\_access\_cidrs) | CIDRs allowed to reach the public EKS API endpoint when cluster\_endpoint\_public\_access is enabled. | `list(string)` | `[]` | no |
| <a name="input_cluster_name"></a> [cluster\_name](#input\_cluster\_name) | Name of the EKS cluster and prefix for related resources. | `string` | `"reducto-ai"` | no |
| <a name="input_datadog_api_key"></a> [datadog\_api\_key](#input\_datadog\_api\_key) | Datadog API key. Leave empty to skip the Datadog install. | `string` | `""` | no |
| <a name="input_datadog_site"></a> [datadog\_site](#input\_datadog\_site) | Datadog site. | `string` | `"us3.datadoghq.com"` | no |
| <a name="input_db_deletion_protection"></a> [db\_deletion\_protection](#input\_db\_deletion\_protection) | Enable RDS deletion protection. | `bool` | `true` | no |
| <a name="input_db_instance_class"></a> [db\_instance\_class](#input\_db\_instance\_class) | Instance class for the Reducto Postgres database. | `string` | `"db.t4g.medium"` | no |
| <a name="input_db_multi_az"></a> [db\_multi\_az](#input\_db\_multi\_az) | Enable Multi-AZ on the RDS instance. | `bool` | `true` | no |
| <a name="input_db_username"></a> [db\_username](#input\_db\_username) | Postgres DB username. | `string` | `"reducto"` | no |
| <a name="input_disable_auth"></a> [disable\_auth](#input\_disable\_auth) | When true, set SKIP\_AUTH=true on Reducto pods so requests don't require a Bearer token. Use only for fully network-isolated deployments where access is enforced upstream. Default false; customers are expected to use hosted studio / Replicated-licensed keys. | `bool` | `false` | no |
| <a name="input_elasticache_apply_immediately"></a> [elasticache\_apply\_immediately](#input\_elasticache\_apply\_immediately) | Apply ElastiCache changes immediately instead of waiting for the maintenance window. | `bool` | `false` | no |
| <a name="input_elasticache_engine_version"></a> [elasticache\_engine\_version](#input\_elasticache\_engine\_version) | Valkey engine version for the ElastiCache replication group. | `string` | `"8.2"` | no |
| <a name="input_elasticache_node_type"></a> [elasticache\_node\_type](#input\_elasticache\_node\_type) | Node type for the ElastiCache replication group. | `string` | `"cache.t4g.small"` | no |
| <a name="input_elasticache_port"></a> [elasticache\_port](#input\_elasticache\_port) | Port used by the ElastiCache replication group. | `number` | `6379` | no |
| <a name="input_elasticache_replica_count"></a> [elasticache\_replica\_count](#input\_elasticache\_replica\_count) | Number of ElastiCache read replicas; set to at least one for automatic failover and Multi-AZ. | `number` | `1` | no |
| <a name="input_elasticache_snapshot_retention_limit"></a> [elasticache\_snapshot\_retention\_limit](#input\_elasticache\_snapshot\_retention\_limit) | Number of days ElastiCache snapshots are retained; set to zero to disable automatic snapshots. | `number` | `7` | no |
| <a name="input_enable_agent_sandbox"></a> [enable\_agent\_sandbox](#input\_enable\_agent\_sandbox) | Install the on-prem agent-service sandbox: the gVisor RuntimeClass, a dedicated tainted sandbox node pool booting sandbox\_ami\_id, VPC CNI NetworkPolicy enforcement, the agent-sandbox controller with a zero-egress sandbox namespace (terraform/shared/agent-sandbox), and the cluster-derived chart values. Turning the agent service on stays in a values file (reducto\_extra\_values\_files). Turning this on enforces every NetworkPolicy in the cluster, not only the sandbox ones. | `bool` | `false` | no |
| <a name="input_enable_cert_manager"></a> [enable\_cert\_manager](#input\_enable\_cert\_manager) | Install cert-manager with a Cloudflare DNS01 ClusterIssuer. Requires cloudflare\_api\_token. Disabled by default; when disabled, ingress TLS is disabled and no Cloudflare resources are created. | `bool` | `false` | no |
| <a name="input_enable_elasticache"></a> [enable\_elasticache](#input\_enable\_elasticache) | Provision a private, TLS-enabled Amazon ElastiCache for Valkey replication group and wire Reducto to it. Opt in when using the new Reducto architecture or another Redis-backed feature. | `bool` | `false` | no |
| <a name="input_enable_gpu_managed_node_group"></a> [enable\_gpu\_managed\_node\_group](#input\_enable\_gpu\_managed\_node\_group) | Create the EKS GPU-backed managed node group (system\_gpu). | `bool` | `false` | no |
| <a name="input_enable_ingress_nginx"></a> [enable\_ingress\_nginx](#input\_enable\_ingress\_nginx) | Install ingress-nginx (provisions an external NLB). Set false for clusters reached via port-forward or an upstream LB; the Reducto chart's Ingress is skipped too when this is false. | `bool` | `true` | no |
| <a name="input_enable_nvidia_device_plugin"></a> [enable\_nvidia\_device\_plugin](#input\_enable\_nvidia\_device\_plugin) | Install the NVIDIA device plugin for GPU workloads. | `bool` | `false` | no |
| <a name="input_enable_otel_collector"></a> [enable\_otel\_collector](#input\_enable\_otel\_collector) | Deploy the OpenTelemetry collector. | `bool` | `false` | no |
| <a name="input_enable_prometheus"></a> [enable\_prometheus](#input\_enable\_prometheus) | Install kube-prometheus-stack + Alertmanager. | `bool` | `true` | no |
| <a name="input_enable_reducto"></a> [enable\_reducto](#input\_enable\_reducto) | Whether to deploy the Reducto application via Helm. | `bool` | `true` | no |
| <a name="input_enable_sandbox_node_firewall"></a> [enable\_sandbox\_node\_firewall](#input\_enable\_sandbox\_node\_firewall) | Add the sandbox-node-firewall systemd unit to the sandbox nodes' user data: drop new connections from pod veths (eni*) to the node's own addresses. NetworkPolicy on EKS does not filter a pod's traffic to its own node, so without it a sandbox pod can reach the node's host-network ports (kubelet, sshd, kube-proxy, aws-node). It also blocks every other node-local endpoint for pods on these nodes (EKS Pod Identity, NodeLocal DNSCache, agents at status.hostIP). Changing it replaces the sandbox nodes. | `bool` | `true` | no |
| <a name="input_enable_vllm_stack"></a> [enable\_vllm\_stack](#input\_enable\_vllm\_stack) | Deploy the vLLM production stack into the cluster. | `bool` | `false` | no |
| <a name="input_helm_release_timeout"></a> [helm\_release\_timeout](#input\_helm\_release\_timeout) | Timeout in seconds for Helm releases. | `number` | `900` | no |
| <a name="input_image_pull_secret_name"></a> [image\_pull\_secret\_name](#input\_image\_pull\_secret\_name) | Name of a pre-existing image-pull Secret to attach to pods via image.pullSecretName. Empty => none. | `string` | `""` | no |
| <a name="input_image_repository_override"></a> [image\_repository\_override](#input\_image\_repository\_override) | Override the Reducto app image repository. Empty uses the chart default. | `string` | `""` | no |
| <a name="input_image_tag_override"></a> [image\_tag\_override](#input\_image\_tag\_override) | Image tag used with image\_repository\_override (e.g. v1.10.8). | `string` | `""` | no |
| <a name="input_otel_auth_token"></a> [otel\_auth\_token](#input\_otel\_auth\_token) | Auth token used by the OpenTelemetry collector ingress. | `string` | `""` | no |
| <a name="input_otel_datadog_api_key"></a> [otel\_datadog\_api\_key](#input\_otel\_datadog\_api\_key) | Datadog API key used by the OpenTelemetry collector Datadog exporter. | `string` | `""` | no |
| <a name="input_otel_host"></a> [otel\_host](#input\_otel\_host) | FQDN for the OpenTelemetry collector ingress. | `string` | `""` | no |
| <a name="input_private_subnets"></a> [private\_subnets](#input\_private\_subnets) | Private subnet CIDRs. Leave empty to auto-compute from vpc\_cidr. | `list(string)` | `[]` | no |
| <a name="input_public_subnets"></a> [public\_subnets](#input\_public\_subnets) | Public subnet CIDRs. Leave empty to auto-compute from vpc\_cidr. | `list(string)` | `[]` | no |
| <a name="input_rds_proxy_security_group_name"></a> [rds\_proxy\_security\_group\_name](#input\_rds\_proxy\_security\_group\_name) | Optional explicit RDS Proxy security-group name. Leave null for the cluster-prefixed default; set to rds\_proxy only while adopting legacy AWS state to avoid replacement. | `string` | `null` | no |
| <a name="input_reducto_extra_values_files"></a> [reducto\_extra\_values\_files](#input\_reducto\_extra\_values\_files) | Paths to additional Helm values files layered last, after the shared and AWS overlays. Use this for deployment-specific workload settings such as the new Reducto architecture. | `list(string)` | `[]` | no |
| <a name="input_reducto_helm_chart"></a> [reducto\_helm\_chart](#input\_reducto\_helm\_chart) | OCI path to the Reducto Helm chart. | `string` | `"oci://registry.reducto.ai/reducto-api/reducto"` | no |
| <a name="input_reducto_helm_chart_version"></a> [reducto\_helm\_chart\_version](#input\_reducto\_helm\_chart\_version) | Reducto Helm chart version. Leave null to use the pinned version in helm/reducto-values/CHART\_VERSION (the version CI renders against). | `string` | `null` | no |
| <a name="input_reducto_helm_repo_password"></a> [reducto\_helm\_repo\_password](#input\_reducto\_helm\_repo\_password) | Password for the Reducto Helm registry. | `string` | n/a | yes |
| <a name="input_reducto_helm_repo_username"></a> [reducto\_helm\_repo\_username](#input\_reducto\_helm\_repo\_username) | Username for the Reducto Helm registry. | `string` | n/a | yes |
| <a name="input_reducto_host"></a> [reducto\_host](#input\_reducto\_host) | Hostname for the Reducto ingress (e.g. reducto.mydomain.com). | `string` | n/a | yes |
| <a name="input_region"></a> [region](#input\_region) | AWS region where resources will be created. | `string` | `"us-east-1"` | no |
| <a name="input_sandbox_ami_id"></a> [sandbox\_ami\_id](#input\_sandbox\_ami\_id) | AMI of the sandbox nodes: an AL2023 EKS-optimized image (nodeadm bootstrap) for the cluster's Kubernetes version with runsc and containerd-shim-runsc-v1 baked in at sandbox\_runsc\_path. Required when enable\_agent\_sandbox is true. An AMI shared from another account must allow this account to launch it; see the KMS note in docs/install/aws.md. | `string` | `""` | no |
| <a name="input_sandbox_ami_kms_key_arn"></a> [sandbox\_ami\_kms\_key\_arn](#input\_sandbox\_ami\_kms\_key\_arn) | ARN of the KMS key that encrypts sandbox\_ami\_id. Needed only with sandbox\_node\_provisioner = managed\_node\_group and an AMI owned by another account: Terraform grants the key to the EC2 Auto Scaling service-linked role, which launches the nodes. Reducto gives it with the AMI ID. Karpenter needs no key ARN. | `string` | `null` | no |
| <a name="input_sandbox_managed_node_group"></a> [sandbox\_managed\_node\_group](#input\_sandbox\_managed\_node\_group) | Sizing of the sandbox EKS managed node group (only with sandbox\_node\_provisioner = managed\_node\_group). On-demand only. The group has a fixed size: it starts with desired\_size nodes and nothing in this root scales it, so size it for the warm pool plus the sessions you expect. Terraform ignores a later change of desired\_size; resize with aws eks update-nodegroup-config, within min\_size and max\_size. | <pre>object({<br/>    instance_types = optional(list(string), ["m7i.xlarge", "m7i.2xlarge"])<br/>    min_size       = optional(number, 0)<br/>    max_size       = optional(number, 10)<br/>    desired_size   = optional(number, 1)<br/>    disk_size_gb   = optional(number, 150)<br/>  })</pre> | `{}` | no |
| <a name="input_sandbox_node_provisioner"></a> [sandbox\_node\_provisioner](#input\_sandbox\_node\_provisioner) | How the sandbox nodes are provisioned: karpenter (a reducto-sandbox NodePool and EC2NodeClass) or managed\_node\_group (an EKS managed node group named sandbox, sized by sandbox\_managed\_node\_group). Both boot sandbox\_ami\_id with the label node-type=reducto-sandbox and the taint reducto.ai/sandbox=true:NoSchedule. Changing it replaces the sandbox nodes: remove the agent service from the release first (docs/install/aws.md). | `string` | `"karpenter"` | no |
| <a name="input_sandbox_node_termination_grace_period"></a> [sandbox\_node\_termination\_grace\_period](#input\_sandbox\_node\_termination\_grace\_period) | How long Karpenter waits for the pods of a sandbox node it is replacing (a new sandbox\_ami\_id, or a deleted node) before it removes the node anyway. Sessions still running then are cut off, so keep it above the longest session: the chart's deep\_extract deadline is 4h. Karpenter only; it applies to nodes created after the change. | `string` | `"4h30m"` | no |
| <a name="input_sandbox_runsc_path"></a> [sandbox\_runsc\_path](#input\_sandbox\_runsc\_path) | Path of the runsc binary in sandbox\_ami\_id. The nodeadm NodeConfig registers it as the containerd runsc runtime (containerd-shim-runsc-v1 must be on containerd's PATH in the same image). | `string` | `"/usr/local/bin/runsc"` | no |
| <a name="input_slack_webhook_url"></a> [slack\_webhook\_url](#input\_slack\_webhook\_url) | Optional Slack webhook URL for Alertmanager. Leave empty to retain Prometheus without Slack delivery. | `string` | `""` | no |
| <a name="input_system_node_ami_release_version"></a> [system\_node\_ami\_release\_version](#input\_system\_node\_ami\_release\_version) | Optional EKS-optimized AMI release version for the system managed node group (e.g. 1.35.0-20260129). Leave null to use the pinned release in eks.tf. | `string` | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to AWS resources. Use this for organization-required cost, environment, and ownership tags. | `map(string)` | `{}` | no |
| <a name="input_vllm_stack_hf_token"></a> [vllm\_stack\_hf\_token](#input\_vllm\_stack\_hf\_token) | Hugging Face token used by the vLLM stack. | `string` | `""` | no |
| <a name="input_vpc_cidr"></a> [vpc\_cidr](#input\_vpc\_cidr) | CIDR block for the VPC. | `string` | `"10.125.0.0/16"` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_agent_sandbox"></a> [agent\_sandbox](#output\_agent\_sandbox) | Agent-service sandbox: node provisioner, AMI and its owner, namespace, controller version, and the agentService.sandboxProviders.k8sAgentSandbox values Terraform passes to the chart. Null when enable\_agent\_sandbox is false. |
| <a name="output_cluster_certificate_authority_data"></a> [cluster\_certificate\_authority\_data](#output\_cluster\_certificate\_authority\_data) | EKS cluster CA bundle. |
| <a name="output_cluster_endpoint"></a> [cluster\_endpoint](#output\_cluster\_endpoint) | EKS control plane endpoint. |
| <a name="output_cluster_name"></a> [cluster\_name](#output\_cluster\_name) | EKS cluster name. |
| <a name="output_cluster_security_group_id"></a> [cluster\_security\_group\_id](#output\_cluster\_security\_group\_id) | Security group attached to the EKS cluster. |
| <a name="output_configure_kubectl"></a> [configure\_kubectl](#output\_configure\_kubectl) | Command to configure kubectl for the EKS cluster. |
| <a name="output_db_instance_endpoint"></a> [db\_instance\_endpoint](#output\_db\_instance\_endpoint) | Connection endpoint for the RDS instance. |
| <a name="output_db_instance_name"></a> [db\_instance\_name](#output\_db\_instance\_name) | RDS database identifier. |
| <a name="output_db_proxy_arn"></a> [db\_proxy\_arn](#output\_db\_proxy\_arn) | RDS Proxy ARN. |
| <a name="output_db_proxy_endpoint"></a> [db\_proxy\_endpoint](#output\_db\_proxy\_endpoint) | RDS Proxy endpoint. |
| <a name="output_elasticache_primary_endpoint"></a> [elasticache\_primary\_endpoint](#output\_elasticache\_primary\_endpoint) | Primary endpoint for the managed Valkey replication group, or null when ElastiCache is disabled. |
| <a name="output_oidc_provider_arn"></a> [oidc\_provider\_arn](#output\_oidc\_provider\_arn) | OIDC provider ARN. |
| <a name="output_private_subnets"></a> [private\_subnets](#output\_private\_subnets) | IDs of the private subnets. |
| <a name="output_public_subnets"></a> [public\_subnets](#output\_public\_subnets) | IDs of the public subnets. |
| <a name="output_reducto_host"></a> [reducto\_host](#output\_reducto\_host) | Hostname where Reducto is reachable. |
| <a name="output_reducto_iam_role_arn"></a> [reducto\_iam\_role\_arn](#output\_reducto\_iam\_role\_arn) | IAM role ARN for the Reducto service account. |
| <a name="output_region"></a> [region](#output\_region) | AWS region. |
| <a name="output_s3_bucket_arn"></a> [s3\_bucket\_arn](#output\_s3\_bucket\_arn) | Reducto storage S3 bucket ARN. |
| <a name="output_s3_bucket_name"></a> [s3\_bucket\_name](#output\_s3\_bucket\_name) | Reducto storage S3 bucket name. |
| <a name="output_vpc_id"></a> [vpc\_id](#output\_vpc\_id) | ID of the VPC. |
<!-- END_TF_DOCS -->
