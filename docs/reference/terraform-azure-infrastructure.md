# Terraform reference: Azure infrastructure

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 4.78, < 5 |
| <a name="requirement_random"></a> [random](#requirement\_random) | ~> 3.7 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | 4.81.0 |
| <a name="provider_random"></a> [random](#provider\_random) | 3.9.0 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_subnet_addrs"></a> [subnet\_addrs](#module\_subnet\_addrs) | hashicorp/subnets/cidr | 1.0.0 |

## Resources

| Name | Type |
|------|------|
| [azurerm_cognitive_account.reducto](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/cognitive_account) | resource |
| [azurerm_kubernetes_cluster.main](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/kubernetes_cluster) | resource |
| [azurerm_kubernetes_cluster_node_pool.reducto](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/kubernetes_cluster_node_pool) | resource |
| [azurerm_kubernetes_cluster_node_pool.sandbox](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/kubernetes_cluster_node_pool) | resource |
| [azurerm_managed_redis.reducto](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/managed_redis) | resource |
| [azurerm_management_lock.postgres](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/management_lock) | resource |
| [azurerm_management_lock.storage_account](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/management_lock) | resource |
| [azurerm_management_lock.storage_container](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/management_lock) | resource |
| [azurerm_postgresql_flexible_server.main](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/postgresql_flexible_server) | resource |
| [azurerm_postgresql_flexible_server_configuration.pgbouncer](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/postgresql_flexible_server_configuration) | resource |
| [azurerm_postgresql_flexible_server_database.reducto](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/postgresql_flexible_server_database) | resource |
| [azurerm_private_dns_zone.postgres](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_zone) | resource |
| [azurerm_private_dns_zone.redis](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_zone) | resource |
| [azurerm_private_dns_zone.reducto](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_zone) | resource |
| [azurerm_private_dns_zone_virtual_network_link.postgres](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_zone_virtual_network_link) | resource |
| [azurerm_private_dns_zone_virtual_network_link.redis](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_zone_virtual_network_link) | resource |
| [azurerm_private_dns_zone_virtual_network_link.reducto](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_zone_virtual_network_link) | resource |
| [azurerm_private_endpoint.redis](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_endpoint) | resource |
| [azurerm_resource_group.main](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/resource_group) | resource |
| [azurerm_role_assignment.aks_network_contributor](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_role_assignment.web_app_routing_dns_contributor](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_storage_account.main](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/storage_account) | resource |
| [azurerm_storage_container.reducto](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/storage_container) | resource |
| [azurerm_subnet.aks](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/subnet) | resource |
| [azurerm_subnet.postgres](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/subnet) | resource |
| [azurerm_subnet.redis](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/subnet) | resource |
| [azurerm_subnet.storage](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/subnet) | resource |
| [azurerm_virtual_network.main](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/virtual_network) | resource |
| [random_password.administrator](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [random_pet.name_prefix](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/pet) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_address_space"></a> [address\_space](#input\_address\_space) | Address space for the Reducto virtual network. | `string` | `"10.201.0.0/16"` | no |
| <a name="input_agent_sandbox_node_pool_max_count"></a> [agent\_sandbox\_node\_pool\_max\_count](#input\_agent\_sandbox\_node\_pool\_max\_count) | Maximum nodes in the sandbox pool. | `number` | `3` | no |
| <a name="input_agent_sandbox_node_pool_min_count"></a> [agent\_sandbox\_node\_pool\_min\_count](#input\_agent\_sandbox\_node\_pool\_min\_count) | Minimum nodes in the sandbox pool. Keep at least 1 so the warm pool has a node to run on. | `number` | `1` | no |
| <a name="input_agent_sandbox_node_pool_os_disk_size_gb"></a> [agent\_sandbox\_node\_pool\_os\_disk\_size\_gb](#input\_agent\_sandbox\_node\_pool\_os\_disk\_size\_gb) | OS disk size of the sandbox nodes. The sandbox pods' emptyDirs (ephemeral storage) live on it. | `number` | `256` | no |
| <a name="input_agent_sandbox_node_pool_vm_size"></a> [agent\_sandbox\_node\_pool\_vm\_size](#input\_agent\_sandbox\_node\_pool\_vm\_size) | VM size of the sandbox node pool. Pod Sandboxing needs a generation 2 x86-64 size with nested virtualization (for example Dsv5); Arm64 is not supported. Each Kata pod VM takes its full memory limit plus the RuntimeClass overhead from the node. | `string` | `"Standard_D8s_v5"` | no |
| <a name="input_aks_builtin_keda_enabled"></a> [aks\_builtin\_keda\_enabled](#input\_aks\_builtin\_keda\_enabled) | AKS-managed KEDA state during legacy migration. Set to false for the infrastructure handoff that disables legacy built-in KEDA, and keep it false afterwards: AKS keeps reporting the disabled profile, so null would plan a change on every run. Null omits the profile for fresh deployments. | `bool` | `null` | no |
| <a name="input_cilium_pod_cidr"></a> [cilium\_pod\_cidr](#input\_cilium\_pod\_cidr) | Opt a NEW cluster into Azure CNI Overlay with this pod CIDR (for example 10.244.0.0/16), used only when enable\_cilium\_dataplane is true. null (default): Azure CNI Node Subnet, where pods take IPs of the AKS subnet. Leave it null on a cluster that already exists: AKS cannot move it to Overlay in the same update as the data plane, and not at all while a network policy engine is on. Must not overlap address\_space, the AKS service CIDR (10.0.0.0/16 by default), or any network routed to the VNet. Setting or changing it later replaces the cluster. | `string` | `null` | no |
| <a name="input_cluster_endpoint_public_access_cidrs"></a> [cluster\_endpoint\_public\_access\_cidrs](#input\_cluster\_endpoint\_public\_access\_cidrs) | IPv4 CIDRs authorized to access the public AKS API endpoint. The VNet address space remains authorized for in-network access. | `list(string)` | `[]` | no |
| <a name="input_default_node_pool_max_count"></a> [default\_node\_pool\_max\_count](#input\_default\_node\_pool\_max\_count) | Maximum nodes in the AKS system pool. | `number` | `5` | no |
| <a name="input_default_node_pool_min_count"></a> [default\_node\_pool\_min\_count](#input\_default\_node\_pool\_min\_count) | Minimum nodes in the AKS system pool. | `number` | `1` | no |
| <a name="input_default_node_pool_only_critical_addons"></a> [default\_node\_pool\_only\_critical\_addons](#input\_default\_node\_pool\_only\_critical\_addons) | Taint the AKS system pool so only critical add-ons run on it. Legacy reducto-onprem-azure clusters have no taint: set false when migrating one, and turn it on later as a separate change, which rotates the pool. | `bool` | `true` | no |
| <a name="input_default_node_pool_vm_size"></a> [default\_node\_pool\_vm\_size](#input\_default\_node\_pool\_vm\_size) | VM size for the AKS system node pool. | `string` | `"Standard_D2s_v3"` | no |
| <a name="input_enable_agent_sandbox"></a> [enable\_agent\_sandbox](#input\_enable\_agent\_sandbox) | Provision the Azure side of the on-prem agent-service sandbox: a dedicated Pod Sandboxing (Kata) node pool, handed to the platform stage in platform\_config.agent\_sandbox. Requires enable\_cilium\_dataplane. Turn on the platform stage's enable\_agent\_sandbox as well. | `bool` | `false` | no |
| <a name="input_enable_cilium_dataplane"></a> [enable\_cilium\_dataplane](#input\_enable\_cilium\_dataplane) | Run AKS on Azure CNI powered by Cilium (network\_data\_plane and network\_policy cilium) instead of Azure Network Policy Manager. The IP mode stays Azure CNI Node Subnet unless cilium\_pod\_cidr is set. Required by enable\_agent\_sandbox. On an existing cluster, turn it on with the documented az aks update first: it is an in-place data plane update that reimages every node pool at once and enforces no NetworkPolicy until it ends. Turning it off again REPLACES the cluster. Read "Agent-service sandbox" in the Azure install guide first; set it on fresh installs that may run the agent service. | `bool` | `false` | no |
| <a name="input_enable_managed_redis"></a> [enable\_managed\_redis](#input\_enable\_managed\_redis) | Provision Azure Managed Redis with a private endpoint and wire its TLS URL to Reducto. Opt in when using the new Reducto architecture or another Redis-backed feature. | `bool` | `false` | no |
| <a name="input_kubernetes_version"></a> [kubernetes\_version](#input\_kubernetes\_version) | AKS Kubernetes version. Null lets Azure select the current default; pin this in production. | `string` | `null` | no |
| <a name="input_location"></a> [location](#input\_location) | Azure region with Availability Zones, PostgreSQL Flexible Server, and the selected VM sizes. | `string` | `"westus3"` | no |
| <a name="input_managed_redis_high_availability_enabled"></a> [managed\_redis\_high\_availability\_enabled](#input\_managed\_redis\_high\_availability\_enabled) | Enable Azure Managed Redis high availability. Disable only for disposable environments. | `bool` | `true` | no |
| <a name="input_managed_redis_sku_name"></a> [managed\_redis\_sku\_name](#input\_managed\_redis\_sku\_name) | Azure Managed Redis SKU. Balanced\_B0 is suitable for small installations and disposable tests; size this for production throughput. | `string` | `"Balanced_B0"` | no |
| <a name="input_name"></a> [name](#input\_name) | Short lowercase prefix used in Azure resource names. | `string` | `"reducto"` | no |
| <a name="input_postgres_high_availability_mode"></a> [postgres\_high\_availability\_mode](#input\_postgres\_high\_availability\_mode) | SameZone, ZoneRedundant, or an empty string to disable PostgreSQL high availability. | `string` | `"SameZone"` | no |
| <a name="input_postgres_password_length"></a> [postgres\_password\_length](#input\_postgres\_password\_length) | Length of the generated PostgreSQL administrator password. Use 16 for initial legacy state adoption. | `number` | `24` | no |
| <a name="input_postgres_pgbouncer_enabled"></a> [postgres\_pgbouncer\_enabled](#input\_postgres\_pgbouncer\_enabled) | Enable the managed PgBouncer connection pooler. | `bool` | `true` | no |
| <a name="input_postgres_sku_name"></a> [postgres\_sku\_name](#input\_postgres\_sku\_name) | PostgreSQL Flexible Server SKU. Use General Purpose or Memory Optimized when PgBouncer is enabled. | `string` | `"GP_Standard_D4ads_v5"` | no |
| <a name="input_postgres_storage_mb"></a> [postgres\_storage\_mb](#input\_postgres\_storage\_mb) | Storage size for PostgreSQL Flexible Server. | `number` | `32768` | no |
| <a name="input_postgres_storage_tier"></a> [postgres\_storage\_tier](#input\_postgres\_storage\_tier) | PostgreSQL Flexible Server storage tier. | `string` | `"P15"` | no |
| <a name="input_postgres_version"></a> [postgres\_version](#input\_postgres\_version) | PostgreSQL Flexible Server major version. | `string` | `"16"` | no |
| <a name="input_private_dns_zone_name"></a> [private\_dns\_zone\_name](#input\_private\_dns\_zone\_name) | Private DNS zone for the Reducto API. | `string` | `"reductoai.onprem"` | no |
| <a name="input_protect_data_resources"></a> [protect\_data\_resources](#input\_protect\_data\_resources) | Create Azure CanNotDelete locks on PostgreSQL and Storage. Unlike Terraform prevent\_destroy, a raw terraform destroy can plan removal of these managed locks followed by the protected resources; use the guarded repository destroy workflow and restrict direct destroy access. Disable only for disposable environments or an explicitly approved teardown. | `bool` | `true` | no |
| <a name="input_reducto_api_subdomain"></a> [reducto\_api\_subdomain](#input\_reducto\_api\_subdomain) | Subdomain within private\_dns\_zone\_name for the Reducto API. | `string` | `"reducto"` | no |
| <a name="input_reducto_node_pool_max_count"></a> [reducto\_node\_pool\_max\_count](#input\_reducto\_node\_pool\_max\_count) | Maximum nodes in the Reducto application pool. | `number` | `50` | no |
| <a name="input_reducto_node_pool_min_count"></a> [reducto\_node\_pool\_min\_count](#input\_reducto\_node\_pool\_min\_count) | Minimum nodes in the Reducto application pool. | `number` | `4` | no |
| <a name="input_reducto_node_pool_vm_size"></a> [reducto\_node\_pool\_vm\_size](#input\_reducto\_node\_pool\_vm\_size) | Compute-optimized amd64 VM size for Reducto workers. | `string` | `"Standard_F16s_v2"` | no |
| <a name="input_resource_group_name"></a> [resource\_group\_name](#input\_resource\_group\_name) | Resource group in which the Azure infrastructure is created. | `string` | `"reducto"` | no |
| <a name="input_storage_account_replication_type"></a> [storage\_account\_replication\_type](#input\_storage\_account\_replication\_type) | Azure Storage replication type. Use ZRS or GRS for stronger production durability. | `string` | `"LRS"` | no |
| <a name="input_subscription_id"></a> [subscription\_id](#input\_subscription\_id) | Azure subscription ID. | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_platform_config"></a> [platform\_config](#output\_platform\_config) | Non-secret Azure infrastructure values required by the platform stage. |
| <a name="output_platform_secrets"></a> [platform\_secrets](#output\_platform\_secrets) | Sensitive Azure credentials and connection values required by the platform stage. Protect both infrastructure and platform state backends accordingly. |
<!-- END_TF_DOCS -->
