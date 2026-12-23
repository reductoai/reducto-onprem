# Terraform reference: Azure platform

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 4.30, < 5 |
| <a name="requirement_external"></a> [external](#requirement\_external) | ~> 2.3 |
| <a name="requirement_helm"></a> [helm](#requirement\_helm) | ~> 3.0 |
| <a name="requirement_kubectl"></a> [kubectl](#requirement\_kubectl) | >= 2.0.0 |
| <a name="requirement_kubernetes"></a> [kubernetes](#requirement\_kubernetes) | >= 2.36, < 3.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | 4.81.0 |
| <a name="provider_external"></a> [external](#provider\_external) | 2.4.0 |
| <a name="provider_helm"></a> [helm](#provider\_helm) | 3.2.0 |
| <a name="provider_kubectl"></a> [kubectl](#provider\_kubectl) | 2.4.1 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_addon_datadog"></a> [addon\_datadog](#module\_addon\_datadog) | ../shared/addon-datadog | n/a |
| <a name="module_addon_keda"></a> [addon\_keda](#module\_addon\_keda) | ../shared/addon-keda | n/a |
| <a name="module_agent_sandbox"></a> [agent\_sandbox](#module\_agent\_sandbox) | ../shared/agent-sandbox | n/a |
| <a name="module_reducto"></a> [reducto](#module\_reducto) | ../shared/reducto-release | n/a |

## Resources

| Name | Type |
|------|------|
| [azurerm_private_link_service.reducto](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_link_service) | resource |
| [helm_release.kube_prometheus_stack](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [helm_release.prometheus_crds](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [kubectl_manifest.agent_sandbox_cilium_egress_deny](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.agent_sandbox_runtime_class](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.monitoring_ns](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.nginx_ingress_controller](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [azurerm_kubernetes_cluster.main](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/kubernetes_cluster) | data source |
| [azurerm_lb.kubernetes_internal](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/lb) | data source |
| [external_external.internal_load_balancer_frontend](https://registry.terraform.io/providers/hashicorp/external/latest/docs/data-sources/external) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_agent_sandbox_cpu"></a> [agent\_sandbox\_cpu](#input\_agent\_sandbox\_cpu) | CPU request and limit of each sandbox pod. Kata gives the pod VM the limit rounded up to whole vCPUs, so the request equals the limit and the scheduler reserves what the VM gets. | `string` | `"1"` | no |
| <a name="input_agent_sandbox_memory"></a> [agent\_sandbox\_memory](#input\_agent\_sandbox\_memory) | Memory request and limit of each sandbox pod, in Mi or Gi. Kata sizes the pod VM from the limit and takes it from the node for the pod's lifetime, so the request equals the limit. A session that needs more is killed inside the VM. | `string` | `"2Gi"` | no |
| <a name="input_agent_sandbox_runtime_class_overhead"></a> [agent\_sandbox\_runtime\_class\_overhead](#input\_agent\_sandbox\_runtime\_class\_overhead) | podFixed overhead of the reducto-kata RuntimeClass (Kata shim, Cloud Hypervisor, virtiofsd on the host). Leave memory unset: Terraform takes it from Microsoft's reference table for agent\_sandbox\_memory (256Mi for a 2Gi pod VM, 374Mi for 4Gi, 512Mi for 8Gi). | <pre>object({<br/>    cpu    = optional(string, "250m")<br/>    memory = optional(string)<br/>  })</pre> | `{}` | no |
| <a name="input_agent_sandbox_warm_pool_size"></a> [agent\_sandbox\_warm\_pool\_size](#input\_agent\_sandbox\_warm\_pool\_size) | Idle sandbox pods kept ready (agentService.sandboxProviders.k8sAgentSandbox.warmPools.pi.size). Keep it above 0: a session on an empty pool waits for a cold Kata pod. | `number` | `2` | no |
| <a name="input_datadog_api_key"></a> [datadog\_api\_key](#input\_datadog\_api\_key) | Datadog API key. Leave empty to skip Datadog. | `string` | `""` | no |
| <a name="input_datadog_site"></a> [datadog\_site](#input\_datadog\_site) | Datadog site. | `string` | `"us3.datadoghq.com"` | no |
| <a name="input_disable_auth"></a> [disable\_auth](#input\_disable\_auth) | Disable Reducto application authentication. Use only on fully isolated networks with upstream access enforcement. | `bool` | `false` | no |
| <a name="input_enable_agent_sandbox"></a> [enable\_agent\_sandbox](#input\_enable\_agent\_sandbox) | Install the Kubernetes side of the on-prem agent-service sandbox: the reducto-kata RuntimeClass, a Cilium egress deny for the sandbox namespace, the agent-sandbox controller with its namespace, deny-all and admission policies (terraform/shared/agent-sandbox), and the cluster part of the chart's agentService.sandboxProviders.k8sAgentSandbox values. Needs an infrastructure stage applied with enable\_agent\_sandbox = true. The application settings that turn the agent service on are a values file in reducto\_extra\_values\_files (docs/install/azure.md, "Agent-service sandbox"). | `bool` | `false` | no |
| <a name="input_enable_keda"></a> [enable\_keda](#input\_enable\_keda) | Install the pinned shared KEDA Helm release. | `bool` | `true` | no |
| <a name="input_enable_private_link_service"></a> [enable\_private\_link\_service](#input\_enable\_private\_link\_service) | Expose the internal ingress load balancer through Azure Private Link Service. | `bool` | `true` | no |
| <a name="input_enable_prometheus"></a> [enable\_prometheus](#input\_enable\_prometheus) | Install kube-prometheus-stack + Alertmanager. Enabled by default; disable only when the customer supplies an equivalent monitoring stack or deliberately accepts losing the built-in metrics and alerts. | `bool` | `true` | no |
| <a name="input_helm_release_timeout"></a> [helm\_release\_timeout](#input\_helm\_release\_timeout) | Timeout in seconds for Azure-owned Helm releases. | `number` | `900` | no |
| <a name="input_infrastructure"></a> [infrastructure](#input\_infrastructure) | Non-secret outputs from the completed Azure infrastructure stage. agent\_sandbox is set only when that stage's enable\_agent\_sandbox is true. | <pre>object({<br/>    name                         = string<br/>    subscription_id              = string<br/>    location                     = string<br/>    resource_group_name          = string<br/>    cluster_name                 = string<br/>    cluster_node_resource_group  = string<br/>    aks_subnet_id                = string<br/>    aks_subnet_name              = string<br/>    reducto_host                 = string<br/>    private_dns_zone_name        = string<br/>    postgres_fqdn                = string<br/>    postgres_administrator_login = string<br/>    storage_account_name         = string<br/>    storage_container_name       = string<br/>    vision_endpoint              = string<br/>    managed_redis_enabled        = bool<br/>    agent_sandbox = optional(object({<br/>      node_pool_id   = string<br/>      node_labels    = map(string)<br/>      node_taint     = object({ key = string, value = string, effect = string })<br/>      network_policy = string<br/>    }))<br/>  })</pre> | n/a | yes |
| <a name="input_infrastructure_secrets"></a> [infrastructure\_secrets](#input\_infrastructure\_secrets) | Sensitive application configuration from the completed Azure infrastructure stage. | <pre>object({<br/>    database_url               = string<br/>    storage_connection_string  = string<br/>    storage_primary_access_key = string<br/>    vision_primary_access_key  = string<br/>    redis_url                  = optional(string)<br/>  })</pre> | n/a | yes |
| <a name="input_internal_load_balancer_frontend_id"></a> [internal\_load\_balancer\_frontend\_id](#input\_internal\_load\_balancer\_frontend\_id) | Exact existing internal load-balancer frontend resource ID. Set only during legacy migration to keep the adopted Private Link Service stable when ingress changes would defer frontend discovery. | `string` | `null` | no |
| <a name="input_internal_load_balancer_frontend_name"></a> [internal\_load\_balancer\_frontend\_name](#input\_internal\_load\_balancer\_frontend\_name) | Exact load-balancer frontend name. Null selects the first frontend after sorting by name and ID. | `string` | `null` | no |
| <a name="input_internal_load_balancer_name"></a> [internal\_load\_balancer\_name](#input\_internal\_load\_balancer\_name) | Name assigned by AKS application routing to its internal load balancer. | `string` | `"kubernetes-internal"` | no |
| <a name="input_keda_take_ownership"></a> [keda\_take\_ownership](#input\_keda\_take\_ownership) | Allow the Helm KEDA release to adopt CRDs left by AKS built-in KEDA. Enable only for the first reviewed legacy migration apply, then return to false. | `bool` | `false` | no |
| <a name="input_load_balancer_readiness_timeout"></a> [load\_balancer\_readiness\_timeout](#input\_load\_balancer\_readiness\_timeout) | Maximum seconds to wait for AKS application routing to create the internal load-balancer frontend. | `number` | `900` | no |
| <a name="input_reducto_extra_values_files"></a> [reducto\_extra\_values\_files](#input\_reducto\_extra\_values\_files) | Paths to additional Helm values files layered last, after the shared and Azure overlays. Use this for deployment-specific workload settings such as the new Reducto architecture. | `list(string)` | `[]` | no |
| <a name="input_reducto_helm_chart_oci"></a> [reducto\_helm\_chart\_oci](#input\_reducto\_helm\_chart\_oci) | OCI path of the Reducto Helm chart. | `string` | `"oci://registry.reducto.ai/reducto-api/reducto"` | no |
| <a name="input_reducto_helm_chart_version"></a> [reducto\_helm\_chart\_version](#input\_reducto\_helm\_chart\_version) | Reducto chart version. Null uses helm/reducto-values/CHART\_VERSION. | `string` | `null` | no |
| <a name="input_reducto_helm_repo_password"></a> [reducto\_helm\_repo\_password](#input\_reducto\_helm\_repo\_password) | Password for the Reducto Helm registry. | `string` | n/a | yes |
| <a name="input_reducto_helm_repo_username"></a> [reducto\_helm\_repo\_username](#input\_reducto\_helm\_repo\_username) | Username for the Reducto Helm registry. | `string` | n/a | yes |
| <a name="input_slack_webhook_url"></a> [slack\_webhook\_url](#input\_slack\_webhook\_url) | Slack webhook URL for Alertmanager. Leave empty to retain the stack without Slack delivery. | `string` | `""` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_agent_sandbox"></a> [agent\_sandbox](#output\_agent\_sandbox) | Agent sandbox namespace, RuntimeClass, and controller version when enable\_agent\_sandbox is true; null otherwise. |
| <a name="output_reducto_host"></a> [reducto\_host](#output\_reducto\_host) | Private hostname configured for the Reducto ingress. |
| <a name="output_reducto_private_link_service_alias"></a> [reducto\_private\_link\_service\_alias](#output\_reducto\_private\_link\_service\_alias) | Alias clients use to request a Private Endpoint connection. |
<!-- END_TF_DOCS -->
