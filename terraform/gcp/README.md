# Reducto on GCP (GKE)

Root Terraform module for deploying Reducto into a GCP project using GKE.

For the full install walkthrough see [docs/install/gcp.md](../../docs/install/gcp.md).

```sh
gcloud auth application-default login
cp terraform.tfvars.example terraform.tfvars   # edit me
terraform init
terraform apply
```

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |
| <a name="requirement_google"></a> [google](#requirement\_google) | >= 6.43.0, < 7 |
| <a name="requirement_google-beta"></a> [google-beta](#requirement\_google-beta) | >= 6.43.0, < 7 |
| <a name="requirement_helm"></a> [helm](#requirement\_helm) | ~> 3.0 |
| <a name="requirement_kubectl"></a> [kubectl](#requirement\_kubectl) | >= 2.0.0 |
| <a name="requirement_kubernetes"></a> [kubernetes](#requirement\_kubernetes) | >= 2.20, < 3.0 |
| <a name="requirement_random"></a> [random](#requirement\_random) | ~> 3.6 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_google"></a> [google](#provider\_google) | 6.50.0 |
| <a name="provider_google-beta"></a> [google-beta](#provider\_google-beta) | 6.50.0 |
| <a name="provider_helm"></a> [helm](#provider\_helm) | 3.2.0 |
| <a name="provider_kubectl"></a> [kubectl](#provider\_kubectl) | 2.4.1 |
| <a name="provider_kubernetes"></a> [kubernetes](#provider\_kubernetes) | 2.38.0 |
| <a name="provider_random"></a> [random](#provider\_random) | 3.9.0 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_addon_datadog"></a> [addon\_datadog](#module\_addon\_datadog) | ../shared/addon-datadog | n/a |
| <a name="module_addon_keda"></a> [addon\_keda](#module\_addon\_keda) | ../shared/addon-keda | n/a |
| <a name="module_agent_sandbox"></a> [agent\_sandbox](#module\_agent\_sandbox) | ../shared/agent-sandbox | n/a |
| <a name="module_cloud_nat"></a> [cloud\_nat](#module\_cloud\_nat) | terraform-google-modules/cloud-nat/google | ~> 5.0 |
| <a name="module_gke"></a> [gke](#module\_gke) | terraform-google-modules/kubernetes-engine/google//modules/private-cluster | ~> 38.0 |
| <a name="module_network"></a> [network](#module\_network) | terraform-google-modules/network/google | >= 7.5 |
| <a name="module_pg"></a> [pg](#module\_pg) | terraform-google-modules/sql-db/google//modules/postgresql | ~> 26.0 |
| <a name="module_private_service_access"></a> [private\_service\_access](#module\_private\_service\_access) | terraform-google-modules/sql-db/google//modules/private_service_access | ~> 26.1 |
| <a name="module_reducto"></a> [reducto](#module\_reducto) | ../shared/reducto-release | n/a |

## Resources

| Name | Type |
|------|------|
| [google-beta_google_container_node_pool.agent_sandbox](https://registry.terraform.io/providers/hashicorp/google-beta/latest/docs/resources/google_container_node_pool) | resource |
| [google_apikeys_key.vision](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/apikeys_key) | resource |
| [google_compute_firewall.agent_sandbox_pods_deny](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_firewall) | resource |
| [google_compute_firewall.agent_sandbox_pool_dns_allow](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_firewall) | resource |
| [google_compute_router.router](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_router) | resource |
| [google_project_iam_member.agent_sandbox_node](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/project_iam_member) | resource |
| [google_project_iam_member.vertex_ai](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/project_iam_member) | resource |
| [google_project_service.services](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/project_service) | resource |
| [google_redis_instance.reducto](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/redis_instance) | resource |
| [google_service_account.agent_sandbox_node](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/service_account) | resource |
| [google_service_account.reducto](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/service_account) | resource |
| [google_service_account_key.reducto](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/service_account_key) | resource |
| [google_storage_bucket.private_bucket](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/storage_bucket) | resource |
| [google_storage_bucket_iam_member.gcs_object_admin](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/storage_bucket_iam_member) | resource |
| [google_storage_hmac_key.s3_compatible_key](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/storage_hmac_key) | resource |
| [helm_release.cert_manager](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.ingress_nginx](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.kube_prometheus_stack](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.nvidia_device_plugin](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.opentelemetry_collector](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.prometheus_crds](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.telegraf](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.vllm_stack](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [kubectl_manifest.cloudflare_api_secret](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.cluster_issuer](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.cluster_issuer_staging](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.monitoring_ns](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.otel_auth_secret](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.otel_datadog_secret](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.prometheus_rules](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.telegraf_secret](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.telegraf_service_monitor](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubernetes_secret_v1.hf_token](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/secret_v1) | resource |
| [random_password.db_password](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [random_string.api_key_name_suffix](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/string) | resource |
| [random_string.bucket_name_suffix](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/string) | resource |
| [random_string.db_name_suffix](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/string) | resource |
| [google_client_config.current](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/client_config) | data source |
| [kubectl_filename_list.prometheus_rules](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/data-sources/filename_list) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_agent_sandbox_allow_pool_dns"></a> [agent\_sandbox\_allow\_pool\_dns](#input\_agent\_sandbox\_allow\_pool\_dns) | Let the sandbox pod range reach port 53 in the cluster pod range (pods\_cidr), above the VPC deny rule. The sandbox pool's DaemonSet pods (the GMP collector, a pod-network monitoring agent) share that range and need kube-dns. The sandbox pods themselves stay cut off by the NetworkPolicy deny-all. false: the full VPC deny, and those DaemonSet pods cannot resolve names. | `bool` | `true` | no |
| <a name="input_agent_sandbox_disk_size_gb"></a> [agent\_sandbox\_disk\_size\_gb](#input\_agent\_sandbox\_disk\_size\_gb) | Boot disk size of each agent sandbox node. Size it for (pods per node x the chart's sandbox ephemeral-storage limit, 10Gi by default) plus about 20Gi of images and logs. | `number` | `200` | no |
| <a name="input_agent_sandbox_disk_type"></a> [agent\_sandbox\_disk\_type](#input\_agent\_sandbox\_disk\_type) | Boot disk type of the agent sandbox nodes. | `string` | `"pd-balanced"` | no |
| <a name="input_agent_sandbox_firewall_logging"></a> [agent\_sandbox\_firewall\_logging](#input\_agent\_sandbox\_firewall\_logging) | Log matches of the VPC firewall rule that denies the sandbox pod range. A sandbox has no egress, so any match is an escape attempt worth seeing. | `bool` | `true` | no |
| <a name="input_agent_sandbox_keep_pods_range"></a> [agent\_sandbox\_keep\_pods\_range](#input\_agent\_sandbox\_keep\_pods\_range) | Keep the agent sandbox pod range on the subnet while enable\_agent\_sandbox is false. Set it to true in the apply that turns the sandbox off: GCP refuses to remove a secondary range that a node pool still uses, and Terraform cannot order that removal after the pool. Remove it in a later apply to drop the range, or leave it: an unused range costs nothing. | `bool` | `false` | no |
| <a name="input_agent_sandbox_machine_type"></a> [agent\_sandbox\_machine\_type](#input\_agent\_sandbox\_machine\_type) | Machine type of the agent sandbox nodes. GKE Sandbox needs a COS image and does not support shared-core types (e2-micro, e2-small, e2-medium). | `string` | `"n2-standard-8"` | no |
| <a name="input_agent_sandbox_max_node_count"></a> [agent\_sandbox\_max\_node\_count](#input\_agent\_sandbox\_max\_node\_count) | Maximum agent sandbox nodes per zone (cluster autoscaler). Must be >= agent\_sandbox\_min\_node\_count. | `number` | `3` | no |
| <a name="input_agent_sandbox_min_node_count"></a> [agent\_sandbox\_min\_node\_count](#input\_agent\_sandbox\_min\_node\_count) | Minimum agent sandbox nodes per zone (cluster autoscaler). The cluster is regional, so the pool has this many nodes in each of its zones. Keep it at 1 or more so the warm pool has somewhere to run. | `number` | `1` | no |
| <a name="input_agent_sandbox_namespace"></a> [agent\_sandbox\_namespace](#input\_agent\_sandbox\_namespace) | Namespace of the sandbox pods (chart agentService.sandboxProviders.k8sAgentSandbox.namespace). Terraform creates it with the restricted Pod Security Standard and a deny-all NetworkPolicy. Must not be the Reducto release namespace. | `string` | `"reducto-agent-sandbox"` | no |
| <a name="input_agent_sandbox_node_service_account_name"></a> [agent\_sandbox\_node\_service\_account\_name](#input\_agent\_sandbox\_node\_service\_account\_name) | account\_id of the dedicated Google service account of the agent sandbox nodes (6-30 characters). Null: reducto-sandbox-<hash of project, region and cluster name>, so two clusters in one project do not share or fight over one account. | `string` | `null` | no |
| <a name="input_agent_sandbox_node_service_account_roles"></a> [agent\_sandbox\_node\_service\_account\_roles](#input\_agent\_sandbox\_node\_service\_account\_roles) | Project roles of the agent sandbox node service account in addition to roles/container.defaultNodeServiceAccount. roles/artifactregistry.reader lets the nodes pull the -agent-sandbox image from Artifact Registry in this project; drop it when the image comes from another registry through an image pull secret. | `list(string)` | <pre>[<br/>  "roles/artifactregistry.reader"<br/>]</pre> | no |
| <a name="input_agent_sandbox_pods_cidr"></a> [agent\_sandbox\_pods\_cidr](#input\_agent\_sandbox\_pods\_cidr) | CIDR of the agent sandbox pod range. Must not overlap the subnet, pod, service, or proxy ranges. Each node takes a /27 at the cluster's 20 pods per node, so a /20 holds 128 sandbox nodes. Immutable on the node pool. | `string` | `"10.135.0.0/20"` | no |
| <a name="input_agent_sandbox_pods_cidr_name"></a> [agent\_sandbox\_pods\_cidr\_name](#input\_agent\_sandbox\_pods\_cidr\_name) | Name of the secondary range on the primary subnet that holds the agent sandbox pod IPs. Only the sandbox pool uses it, so the VPC firewall can name sandbox pods by source range. | `string` | `"reducto-sandbox-pods-range"` | no |
| <a name="input_agent_sandbox_warm_pool_size"></a> [agent\_sandbox\_warm\_pool\_size](#input\_agent\_sandbox\_warm\_pool\_size) | Idle sandbox pods kept ready for agent-service sessions (chart agentService.sandboxProviders.k8sAgentSandbox.warmPools.pi.size). Keep it above 0: a session on an empty pool waits for a cold pod, and the agent service's on-prem warm-up gate needs a pool to wait for. | `number` | `2` | no |
| <a name="input_billing_project_id"></a> [billing\_project\_id](#input\_billing\_project\_id) | Billing project for user-project-override. Defaults to project\_id. | `string` | `""` | no |
| <a name="input_bucket_name_prefix"></a> [bucket\_name\_prefix](#input\_bucket\_name\_prefix) | Prefix used for the private GCS bucket name. | `string` | `"reducto"` | no |
| <a name="input_cloudflare_api_token"></a> [cloudflare\_api\_token](#input\_cloudflare\_api\_token) | Cloudflare API token for the cert-manager DNS01 solver. Required when enable\_cert\_manager is true. | `string` | `""` | no |
| <a name="input_cluster_name"></a> [cluster\_name](#input\_cluster\_name) | Name of the GKE cluster. | `string` | `"reducto-cluster"` | no |
| <a name="input_control_plane_allowed_cidrs"></a> [control\_plane\_allowed\_cidrs](#input\_control\_plane\_allowed\_cidrs) | CIDRs allowed to reach the public GKE control plane endpoint. The VPC, pod, and service CIDRs remain authorized for in-network access. | `list(string)` | `[]` | no |
| <a name="input_database_password"></a> [database\_password](#input\_database\_password) | Existing Cloud SQL application password to preserve during legacy migration. Null generates a sensitive password for a fresh deployment. | `string` | `null` | no |
| <a name="input_datadog_api_key"></a> [datadog\_api\_key](#input\_datadog\_api\_key) | Datadog API key. Leave empty to skip the Datadog install. | `string` | `""` | no |
| <a name="input_datadog_site"></a> [datadog\_site](#input\_datadog\_site) | Datadog site. | `string` | `"us3.datadoghq.com"` | no |
| <a name="input_db_availability_type"></a> [db\_availability\_type](#input\_db\_availability\_type) | Availability type for the Cloud SQL instance. | `string` | `"REGIONAL"` | no |
| <a name="input_db_tier"></a> [db\_tier](#input\_db\_tier) | Cloud SQL tier. | `string` | `"db-custom-4-8192"` | no |
| <a name="input_deletion_protection"></a> [deletion\_protection](#input\_deletion\_protection) | Enable deletion protection on cluster + database. | `bool` | `true` | no |
| <a name="input_disable_auth"></a> [disable\_auth](#input\_disable\_auth) | When true, set SKIP\_AUTH=true on Reducto pods so requests don't require a Bearer token. Use only for fully network-isolated deployments where access is enforced upstream. Default false; customers are expected to use hosted studio / Replicated-licensed keys. | `bool` | `false` | no |
| <a name="input_enable_agent_sandbox"></a> [enable\_agent\_sandbox](#input\_enable\_agent\_sandbox) | Install the on-prem agent-service sandbox: a GKE Sandbox (gVisor) node pool on its own pod range, a VPC firewall deny for that range, the agent-sandbox controller with its namespace, deny-all and admission policies (terraform/shared/agent-sandbox), and the cluster part of the chart's agentService.sandboxProviders.k8sAgentSandbox values. Requires enable\_dataplane\_v2. The application settings that turn the agent service on are a values file (docs/install/gcp.md, "Agent-service sandbox"). | `bool` | `false` | no |
| <a name="input_enable_apis"></a> [enable\_apis](#input\_enable\_apis) | GCP services to enable on the project. | `list(string)` | <pre>[<br/>  "aiplatform.googleapis.com",<br/>  "cloudresourcemanager.googleapis.com",<br/>  "compute.googleapis.com",<br/>  "container.googleapis.com",<br/>  "iam.googleapis.com",<br/>  "sqladmin.googleapis.com",<br/>  "servicenetworking.googleapis.com",<br/>  "storage.googleapis.com",<br/>  "apikeys.googleapis.com",<br/>  "vision.googleapis.com",<br/>  "redis.googleapis.com",<br/>  "serviceusage.googleapis.com"<br/>]</pre> | no |
| <a name="input_enable_cert_manager"></a> [enable\_cert\_manager](#input\_enable\_cert\_manager) | Install cert-manager with a Cloudflare DNS01 ClusterIssuer. Requires cloudflare\_api\_token. Disabled by default; when disabled, ingress TLS is disabled and no Cloudflare resources are created. | `bool` | `false` | no |
| <a name="input_enable_dataplane_v2"></a> [enable\_dataplane\_v2](#input\_enable\_dataplane\_v2) | Create the cluster with GKE Dataplane V2 (datapath\_provider = ADVANCED\_DATAPATH), which enforces NetworkPolicy. Required by enable\_agent\_sandbox. GKE can set the datapath only at cluster creation: turning this on for an existing cluster that runs the legacy datapath REPLACES the cluster (deletion\_protection, on by default, makes that apply fail instead). Set it on fresh installs that may run the agent service. | `bool` | `false` | no |
| <a name="input_enable_gpu_node_pool"></a> [enable\_gpu\_node\_pool](#input\_enable\_gpu\_node\_pool) | Add a GPU-backed GKE node pool. | `bool` | `false` | no |
| <a name="input_enable_ingress_nginx"></a> [enable\_ingress\_nginx](#input\_enable\_ingress\_nginx) | Install the community ingress-nginx controller and GKE internal L4 load balancer. Disabled by default so GCP uses managed gce-internal ingress; enable only when the nginx controller is intentional. | `bool` | `false` | no |
| <a name="input_enable_managed_redis"></a> [enable\_managed\_redis](#input\_enable\_managed\_redis) | Provision a private, authenticated, TLS-enabled Memorystore for Redis instance and wire Reducto to it. Opt in when using the new Reducto architecture or another Redis-backed feature. | `bool` | `false` | no |
| <a name="input_enable_nvidia_device_plugin"></a> [enable\_nvidia\_device\_plugin](#input\_enable\_nvidia\_device\_plugin) | Install the NVIDIA device plugin DaemonSet. | `bool` | `false` | no |
| <a name="input_enable_otel_collector"></a> [enable\_otel\_collector](#input\_enable\_otel\_collector) | Deploy the OpenTelemetry collector. | `bool` | `false` | no |
| <a name="input_enable_prometheus"></a> [enable\_prometheus](#input\_enable\_prometheus) | Install kube-prometheus-stack + Alertmanager. | `bool` | `true` | no |
| <a name="input_enable_vllm_stack"></a> [enable\_vllm\_stack](#input\_enable\_vllm\_stack) | Deploy the vLLM production stack. Requires enable\_gpu\_node\_pool with H100 nodes. | `bool` | `false` | no |
| <a name="input_extra_node_pools"></a> [extra\_node\_pools](#input\_extra\_node\_pools) | Additional node pools to pass through to the GKE module. | `list(map(any))` | `[]` | no |
| <a name="input_gpu_accelerator_count"></a> [gpu\_accelerator\_count](#input\_gpu\_accelerator\_count) | Number of GPUs per node. | `number` | `1` | no |
| <a name="input_gpu_accelerator_type"></a> [gpu\_accelerator\_type](#input\_gpu\_accelerator\_type) | GPU accelerator type. Defaults to nvidia-l4. Use nvidia-h100-80gb for vLLM. | `string` | `"nvidia-l4"` | no |
| <a name="input_gpu_arch"></a> [gpu\_arch](#input\_gpu\_arch) | Label value applied to the GPU node pool as gpu\_arch=. vLLM model specs select on this label. | `string` | `"NVIDIAL4"` | no |
| <a name="input_gpu_machine_type"></a> [gpu\_machine\_type](#input\_gpu\_machine\_type) | Machine type for the GPU node pool. Defaults to g2-standard-12 (NVIDIA L4). Use a3-highgpu-8g for H100. | `string` | `"g2-standard-12"` | no |
| <a name="input_helm_release_timeout"></a> [helm\_release\_timeout](#input\_helm\_release\_timeout) | Timeout in seconds for Helm releases. | `number` | `900` | no |
| <a name="input_kubernetes_version"></a> [kubernetes\_version](#input\_kubernetes\_version) | GKE control-plane Kubernetes version. Keep latest to preserve the legacy root's current behavior; pin the live version during migration and for reproducible fresh installs. | `string` | `"latest"` | no |
| <a name="input_managed_redis_memory_size_gb"></a> [managed\_redis\_memory\_size\_gb](#input\_managed\_redis\_memory\_size\_gb) | Memory capacity of the Memorystore instance in GiB. | `number` | `5` | no |
| <a name="input_managed_redis_tier"></a> [managed\_redis\_tier](#input\_managed\_redis\_tier) | Memorystore service tier. STANDARD\_HA is recommended for production; use BASIC only for disposable environments. | `string` | `"STANDARD_HA"` | no |
| <a name="input_managed_redis_version"></a> [managed\_redis\_version](#input\_managed\_redis\_version) | Memorystore Redis version. | `string` | `"REDIS_7_2"` | no |
| <a name="input_mount_managed_redis_ca"></a> [mount\_managed\_redis\_ca](#input\_mount\_managed\_redis\_ca) | Override whether Memorystore's private CA bundle is mounted into Reducto, letting the application verify the instance's certificate chain and hostname. Leave null to follow the pinned chart: the mount enables itself once the pin moves to a release supporting redis.tls.*, and stays off for releases known to ignore those values. Set false to keep an instance provisioned without the application consuming it. | `bool` | `null` | no |
| <a name="input_network_name"></a> [network\_name](#input\_network\_name) | VPC network name. | `string` | `"reducto-network"` | no |
| <a name="input_otel_auth_token"></a> [otel\_auth\_token](#input\_otel\_auth\_token) | Auth token used by the OpenTelemetry collector ingress. | `string` | `""` | no |
| <a name="input_otel_datadog_api_key"></a> [otel\_datadog\_api\_key](#input\_otel\_datadog\_api\_key) | Datadog API key used by the OpenTelemetry collector Datadog exporter. | `string` | `"admin"` | no |
| <a name="input_otel_host"></a> [otel\_host](#input\_otel\_host) | FQDN for the OpenTelemetry collector ingress. | `string` | `""` | no |
| <a name="input_pods_cidr"></a> [pods\_cidr](#input\_pods\_cidr) | Pods CIDR block. | `string` | `"10.131.0.0/16"` | no |
| <a name="input_pods_cidr_name"></a> [pods\_cidr\_name](#input\_pods\_cidr\_name) | Name of the pods CIDR range. | `string` | `"reducto-pods-range"` | no |
| <a name="input_primary_machine_type"></a> [primary\_machine\_type](#input\_primary\_machine\_type) | Machine type for the primary node pool. | `string` | `"c2d-highcpu-8"` | no |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | GCP project where infrastructure is created. | `string` | n/a | yes |
| <a name="input_reducto_extra_values_files"></a> [reducto\_extra\_values\_files](#input\_reducto\_extra\_values\_files) | Paths to additional Helm values files layered last, after the shared and GCP overlays. Use this for deployment-specific workload settings such as the new Reducto architecture. | `list(string)` | `[]` | no |
| <a name="input_reducto_helm_chart_oci"></a> [reducto\_helm\_chart\_oci](#input\_reducto\_helm\_chart\_oci) | OCI path of the Reducto Helm chart. | `string` | `"oci://registry.reducto.ai/reducto-api/reducto"` | no |
| <a name="input_reducto_helm_chart_version"></a> [reducto\_helm\_chart\_version](#input\_reducto\_helm\_chart\_version) | Reducto Helm chart version. Leave null to use the pinned version in helm/reducto-values/CHART\_VERSION (the version CI renders against). | `string` | `null` | no |
| <a name="input_reducto_helm_repo_password"></a> [reducto\_helm\_repo\_password](#input\_reducto\_helm\_repo\_password) | Password for the Reducto Helm registry. | `string` | n/a | yes |
| <a name="input_reducto_helm_repo_username"></a> [reducto\_helm\_repo\_username](#input\_reducto\_helm\_repo\_username) | Username for the Reducto Helm registry. | `string` | n/a | yes |
| <a name="input_reducto_host"></a> [reducto\_host](#input\_reducto\_host) | Hostname for the Reducto ingress. | `string` | n/a | yes |
| <a name="input_reducto_service_account_name"></a> [reducto\_service\_account\_name](#input\_reducto\_service\_account\_name) | Name of the GCP service account that Reducto workloads use. | `string` | `"reducto-sa"` | no |
| <a name="input_region"></a> [region](#input\_region) | GCP region. | `string` | `"us-west1"` | no |
| <a name="input_regional_proxy_subnet_cidr"></a> [regional\_proxy\_subnet\_cidr](#input\_regional\_proxy\_subnet\_cidr) | CIDR block for the regional proxy subnet (internal load balancing). | `string` | `"10.129.0.0/16"` | no |
| <a name="input_regional_proxy_subnet_name"></a> [regional\_proxy\_subnet\_name](#input\_regional\_proxy\_subnet\_name) | Regional proxy subnet name. | `string` | `"reducto-regional-proxy"` | no |
| <a name="input_router_name"></a> [router\_name](#input\_router\_name) | Cloud Router name used for NAT. | `string` | `"reducto-nat-router"` | no |
| <a name="input_secondary_machine_type"></a> [secondary\_machine\_type](#input\_secondary\_machine\_type) | Machine type for the secondary node pool. | `string` | `"c2d-highcpu-16"` | no |
| <a name="input_services_cidr"></a> [services\_cidr](#input\_services\_cidr) | Services CIDR block. | `string` | `"10.133.0.0/16"` | no |
| <a name="input_services_cidr_name"></a> [services\_cidr\_name](#input\_services\_cidr\_name) | Name of the services CIDR range. | `string` | `"reducto-services-range"` | no |
| <a name="input_slack_webhook_url"></a> [slack\_webhook\_url](#input\_slack\_webhook\_url) | Optional Slack webhook URL for Alertmanager. Leave empty to retain Prometheus without Slack delivery. | `string` | `""` | no |
| <a name="input_subnet_cidr"></a> [subnet\_cidr](#input\_subnet\_cidr) | CIDR block for the primary subnet. | `string` | `"10.127.0.0/16"` | no |
| <a name="input_subnet_name"></a> [subnet\_name](#input\_subnet\_name) | Primary subnet name. | `string` | `"reducto-subnet"` | no |
| <a name="input_vllm_stack_hf_token"></a> [vllm\_stack\_hf\_token](#input\_vllm\_stack\_hf\_token) | Hugging Face token used by vLLM for model access. | `string` | `""` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_agent_sandbox"></a> [agent\_sandbox](#output\_agent\_sandbox) | Agent-service sandbox: node pool, pod range, namespace, and the agentService.sandboxProviders.k8sAgentSandbox values Terraform passes to the chart. Null when enable\_agent\_sandbox is false. |
| <a name="output_bucket_name"></a> [bucket\_name](#output\_bucket\_name) | Private GCS bucket name. |
| <a name="output_bucket_url"></a> [bucket\_url](#output\_bucket\_url) | Private GCS bucket URL. |
| <a name="output_cluster_endpoint"></a> [cluster\_endpoint](#output\_cluster\_endpoint) | GKE endpoint. |
| <a name="output_cluster_name"></a> [cluster\_name](#output\_cluster\_name) | GKE cluster name. |
| <a name="output_database_url"></a> [database\_url](#output\_database\_url) | Cloud SQL Postgres connection URL. |
| <a name="output_google_access_key_id"></a> [google\_access\_key\_id](#output\_google\_access\_key\_id) | S3-compatible access key ID for the bucket. |
| <a name="output_google_secret_access_key"></a> [google\_secret\_access\_key](#output\_google\_secret\_access\_key) | S3-compatible secret access key for the bucket. |
| <a name="output_managed_redis_ca_certificate"></a> [managed\_redis\_ca\_certificate](#output\_managed\_redis\_ca\_certificate) | Memorystore's private CA bundle, or null when managed Redis is disabled. Public certificate material, not a credential: use it to verify the instance out of band, for example with openssl or redis-cli during a migration rehearsal. |
| <a name="output_managed_redis_endpoint"></a> [managed\_redis\_endpoint](#output\_managed\_redis\_endpoint) | Private endpoint for Memorystore, or null when managed Redis is disabled. |
| <a name="output_reducto_namespace"></a> [reducto\_namespace](#output\_reducto\_namespace) | Kubernetes namespace Reducto was installed into. |
| <a name="output_service_account_key"></a> [service\_account\_key](#output\_service\_account\_key) | Key for the Reducto GCP service account. |
| <a name="output_vpc_network_name"></a> [vpc\_network\_name](#output\_vpc\_network\_name) | VPC network that was created. |
<!-- END_TF_DOCS -->
