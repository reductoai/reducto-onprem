# agent-sandbox

Cloud-neutral Kubernetes prerequisites of the on-prem agent-service
sandbox. The AWS, GCP, and Azure roots call it after they have created the
dedicated sandbox node pool and made the sandbox RuntimeClass available. See
[Agent sandbox](../../../docs/reference/agent-sandbox.md) for the design and the
split with the Reducto chart.

What it installs:

- the [kubernetes-sigs/agent-sandbox](https://github.com/kubernetes-sigs/agent-sandbox)
  controller v1.0.9 with `--extensions` and its CRDs, from the vendored bundles
  in `manifests/agent-sandbox/` (two replicas, restricted PSS, image pinned by
  digest, cluster-wide write RBAC narrowed to a namespaced Role);
- the `restrict-controller-pod-create` ValidatingAdmissionPolicy (the
  controller may create pods only in the sandbox namespace);
- the sandbox namespace (restricted PSS) and its `deny-all` NetworkPolicy with
  no egress at all, DNS included;
- ValidatingAdmissionPolicies: sandbox pods must use the sandbox RuntimeClass,
  mount no ServiceAccount token, select the sandbox pool, and use no host
  namespace; SandboxTemplates must be `Unmanaged`; no NetworkPolicy (or listed
  extra policy kind) with egress in the sandbox namespace; `deny-all` itself
  cannot be changed or deleted (delete the `agent-sandbox-deny-all-locked`
  binding first to remove it on purpose);
- optional least-privilege RBAC for the identity that runs `helm install`.

Requirements on the cluster, checked by the calling root: Kubernetes 1.30 or
later (ValidatingAdmissionPolicy v1), a CNI that enforces NetworkPolicy
including the path from a pod to its own node, and the RuntimeClass named by
`runtime_class_name`.

## Usage

```hcl
module "agent_sandbox" {
  source = "../shared/agent-sandbox"

  # Wait for the sandbox pool (and the RuntimeClass, where the root creates it).
  # Do not put depends_on on this module block: it defers the manifest data
  # sources to apply time and breaks their for_each.
  cluster_ready = google_container_node_pool.sandbox.id

  runtime_class_name = "gvisor"
  sandbox_node_selector = {
    "node-type"              = "reducto-sandbox"
    "sandbox.gke.io/runtime" = "gvisor"
  }
  sandbox_tolerations = [
    { key = "reducto.ai/sandbox", value = "true", effect = "NoSchedule" },
    { key = "sandbox.gke.io/runtime", value = "gvisor", effect = "NoSchedule" },
  ]
  denied_egress_policy_resources = [
    { api_group = "networking.gke.io", resource = "fqdnnetworkpolicies" },
  ]
}

# Chart values: agentService.sandboxProviders.k8sAgentSandbox
#   merge(module.agent_sandbox.k8s_agent_sandbox_values, { enabled = true, warmPools = { ... } })
```

The `kubectl` provider (`alekc/kubectl`) is passed in by the root.

## Updating the controller

The bundles are upstream release assets with the declared modifications of
`manifests/agent-sandbox/patch.py` applied. Do not hand-edit them. After a
version bump in `patch.py`:

```sh
uv run --with pyyaml python3 manifests/agent-sandbox/patch.py          # regenerate
uv run --with pyyaml python3 manifests/agent-sandbox/patch.py --check  # verify
```

Update `controller_version` in `main.tf` to match.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.4 |
| <a name="requirement_kubectl"></a> [kubectl](#requirement\_kubectl) | >= 2.0.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_kubectl"></a> [kubectl](#provider\_kubectl) | >= 2.0.0 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [kubectl_manifest.controller_critical_pods_quota](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.controller_namespace](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.controller_pdb](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.controller_vap](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.controller_workloads_binding](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.controller_workloads_role](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.core](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.extensions](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.installer_role](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.installer_role_binding](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.installer_runtimeclass_reader](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.installer_runtimeclass_reader_binding](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.sandbox_admission](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.sandbox_deny_all](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [kubectl_manifest.sandbox_namespace](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/resources/manifest) | resource |
| [terraform_data.cluster_ready](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [kubectl_file_documents.controller_vap](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/data-sources/file_documents) | data source |
| [kubectl_file_documents.core](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/data-sources/file_documents) | data source |
| [kubectl_file_documents.extensions](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/data-sources/file_documents) | data source |
| [kubectl_file_documents.sandbox_admission](https://registry.terraform.io/providers/alekc/kubectl/latest/docs/data-sources/file_documents) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_cluster_ready"></a> [cluster\_ready](#input\_cluster\_ready) | Any value that is known only once the cluster can take these objects: the sandbox node pool ID, the RuntimeClass name from its resource, the ID of a data source that carries the cluster postconditions. Every Kubernetes object in this module waits for it. Use this instead of depends\_on on the module block, which defers the manifest data sources to apply time and breaks their for\_each. | `any` | `null` | no |
| <a name="input_controller_node_selector"></a> [controller\_node\_selector](#input\_controller\_node\_selector) | nodeSelector of the agent-sandbox controller Deployment, normally the system node pool (e.g. { "worker-type" = "system" } on the AWS root). Empty: no selector; the sandbox pool's taints still keep the controller off sandbox nodes. | `map(string)` | `{}` | no |
| <a name="input_controller_tolerations"></a> [controller\_tolerations](#input\_controller\_tolerations) | Tolerations of the agent-sandbox controller Deployment for the system pool's taints (e.g. CriticalAddonsOnly Exists NoSchedule). Never tolerate the sandbox pool's taint here. Null attributes are dropped. | <pre>list(object({<br/>    key      = optional(string)<br/>    operator = optional(string, "Equal")<br/>    value    = optional(string)<br/>    effect   = optional(string)<br/>  }))</pre> | `[]` | no |
| <a name="input_denied_egress_policy_resources"></a> [denied\_egress\_policy\_resources](#input\_denied\_egress\_policy\_resources) | Extra policy kinds that are refused in the sandbox namespace outright, because they can open egress that the namespaced NetworkPolicy check cannot see. Cloud- or CNI-specific, so empty by default. Examples: GKE FQDN network policy { api\_group = "networking.gke.io", resource = "fqdnnetworkpolicies" }; Cilium { api\_group = "cilium.io", resource = "ciliumnetworkpolicies" }. Kubernetes NetworkPolicies are always checked (no egress rule allowed). | <pre>list(object({<br/>    api_group = string<br/>    resource  = string<br/>  }))</pre> | `[]` | no |
| <a name="input_installer_subjects"></a> [installer\_subjects](#input\_installer\_subjects) | RBAC subjects (the identity that runs `helm install`) granted the sandbox-namespace rights the chart needs: Role/RoleBinding/Secret/NetworkPolicy/SandboxTemplate/SandboxWarmPool write, the verbs the chart's agent-service Role grants, and get on the sandbox RuntimeClass. Empty: none (the installer is cluster-admin). Rights in the release namespace are not covered here. | <pre>list(object({<br/>    kind      = string<br/>    name      = string<br/>    namespace = optional(string)<br/>  }))</pre> | `[]` | no |
| <a name="input_pss_version"></a> [pss\_version](#input\_pss\_version) | Pod Security Standards version pinned on the controller and sandbox namespaces (latest, or a minor such as v1.33). | `string` | `"latest"` | no |
| <a name="input_runtime_class_name"></a> [runtime\_class\_name](#input\_runtime\_class\_name) | RuntimeClass of the sandbox pods (chart runtimeClassName), e.g. gvisor (GKE Sandbox, gVisor on EKS) or a Kata class (AKS Pod Sandboxing). The admission policy refuses sandbox pods without it. The module does not create the RuntimeClass: the cloud root or the platform provides it. | `string` | n/a | yes |
| <a name="input_sandbox_namespace"></a> [sandbox\_namespace](#input\_sandbox\_namespace) | Namespace of the sandbox pods (chart agentService.sandboxProviders.k8sAgentSandbox.namespace). The module creates it with the restricted Pod Security Standard and a deny-all NetworkPolicy. Must not be the Reducto release namespace. | `string` | `"reducto-agent-sandbox"` | no |
| <a name="input_sandbox_node_selector"></a> [sandbox\_node\_selector](#input\_sandbox\_node\_selector) | Labels of the dedicated sandbox node pool. Rendered into the chart nodeSelector, and the admission policy refuses sandbox pods that do not select every one of them, so a sandbox pod never lands on a general-purpose node that happens to run the same runtime. Include any label the platform adds for the runtime (e.g. sandbox.gke.io/runtime = gvisor on GKE). | `map(string)` | <pre>{<br/>  "node-type": "reducto-sandbox"<br/>}</pre> | no |
| <a name="input_sandbox_tolerations"></a> [sandbox\_tolerations](#input\_sandbox\_tolerations) | Tolerations of the sandbox pods for the sandbox pool's taints (chart tolerations). A RuntimeClass with scheduling.tolerations adds them as well; a duplicate is harmless. Null attributes are dropped. | <pre>list(object({<br/>    key      = optional(string)<br/>    operator = optional(string, "Equal")<br/>    value    = optional(string)<br/>    effect   = optional(string)<br/>  }))</pre> | <pre>[<br/>  {<br/>    "effect": "NoSchedule",<br/>    "key": "reducto.ai/sandbox",<br/>    "value": "true"<br/>  }<br/>]</pre> | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_agent_sandbox_controller_version"></a> [agent\_sandbox\_controller\_version](#output\_agent\_sandbox\_controller\_version) | Vendored kubernetes-sigs/agent-sandbox release. |
| <a name="output_controller_namespace"></a> [controller\_namespace](#output\_controller\_namespace) | Namespace of the agent-sandbox controller. |
| <a name="output_k8s_agent_sandbox_values"></a> [k8s\_agent\_sandbox\_values](#output\_k8s\_agent\_sandbox\_values) | The cluster-specific part of agentService.sandboxProviders.k8sAgentSandbox. Merge with enabled, warmPools, image, resources, and auth in the values. Depends on every object of this module, so a helm\_release that reads it installs only after the controller, CRDs, deny-all, and admission policies exist. |
| <a name="output_runtime_class_name"></a> [runtime\_class\_name](#output\_runtime\_class\_name) | agentService.sandboxProviders.k8sAgentSandbox.runtimeClassName. |
| <a name="output_sandbox_namespace"></a> [sandbox\_namespace](#output\_sandbox\_namespace) | agentService.sandboxProviders.k8sAgentSandbox.namespace. |
| <a name="output_sandbox_node_selector"></a> [sandbox\_node\_selector](#output\_sandbox\_node\_selector) | agentService.sandboxProviders.k8sAgentSandbox.nodeSelector (the labels the admission policy requires). |
| <a name="output_sandbox_tolerations"></a> [sandbox\_tolerations](#output\_sandbox\_tolerations) | agentService.sandboxProviders.k8sAgentSandbox.tolerations, null attributes dropped. |
<!-- END_TF_DOCS -->
