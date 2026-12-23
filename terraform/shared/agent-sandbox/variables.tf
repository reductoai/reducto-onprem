################################################################################
# Ordering
################################################################################

variable "cluster_ready" {
  description = "Any value that is known only once the cluster can take these objects: the sandbox node pool ID, the RuntimeClass name from its resource, the ID of a data source that carries the cluster postconditions. Every Kubernetes object in this module waits for it. Use this instead of depends_on on the module block, which defers the manifest data sources to apply time and breaks their for_each."
  type        = any
  default     = null
}

################################################################################
# Sandbox namespace and pods
################################################################################

variable "sandbox_namespace" {
  description = "Namespace of the sandbox pods (chart agentService.sandboxProviders.k8sAgentSandbox.namespace). The module creates it with the restricted Pod Security Standard and a deny-all NetworkPolicy. Must not be the Reducto release namespace."
  type        = string
  default     = "reducto-agent-sandbox"

  validation {
    condition     = can(regex("^[a-z0-9]([-a-z0-9]{0,61}[a-z0-9])?$", var.sandbox_namespace))
    error_message = "sandbox_namespace must be a DNS-1123 label (lowercase alphanumerics and '-', at most 63 characters)."
  }

  validation {
    condition     = !contains(["agent-sandbox-system", "default", "kube-system", "kube-public", "kube-node-lease"], var.sandbox_namespace)
    error_message = "sandbox_namespace must be a dedicated namespace, not agent-sandbox-system (the controller), default, or a kube-* system namespace."
  }
}

variable "runtime_class_name" {
  description = "RuntimeClass of the sandbox pods (chart runtimeClassName), e.g. gvisor (GKE Sandbox, gVisor on EKS) or a Kata class (AKS Pod Sandboxing). The admission policy refuses sandbox pods without it. The module does not create the RuntimeClass: the cloud root or the platform provides it."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]([-a-z0-9.]{0,251}[a-z0-9])?$", var.runtime_class_name))
    error_message = "runtime_class_name must be a DNS-1123 subdomain."
  }

  validation {
    condition     = var.runtime_class_name != "runc"
    error_message = "runtime_class_name must name a sandbox runtime (gVisor or Kata), not runc: runc pods share the node kernel."
  }
}

variable "sandbox_node_selector" {
  description = "Labels of the dedicated sandbox node pool. Rendered into the chart nodeSelector, and the admission policy refuses sandbox pods that do not select every one of them, so a sandbox pod never lands on a general-purpose node that happens to run the same runtime. Include any label the platform adds for the runtime (e.g. sandbox.gke.io/runtime = gvisor on GKE)."
  type        = map(string)
  default = {
    "node-type" = "reducto-sandbox"
  }

  validation {
    condition     = length(var.sandbox_node_selector) > 0
    error_message = "sandbox_node_selector must name at least one label of the dedicated sandbox node pool."
  }

  # Keys and values are rendered into CEL string literals; the Kubernetes
  # label syntax rules out quotes and backslashes.
  validation {
    condition = alltrue([
      for k, v in var.sandbox_node_selector :
      can(regex("^([a-z0-9]([-a-z0-9.]{0,251}[a-z0-9])?/)?[A-Za-z0-9]([-A-Za-z0-9_.]{0,61}[A-Za-z0-9])?$", k)) &&
      can(regex("^([A-Za-z0-9]([-A-Za-z0-9_.]{0,61}[A-Za-z0-9])?)?$", v))
    ])
    error_message = "sandbox_node_selector keys and values must be valid Kubernetes label keys and values."
  }
}

variable "sandbox_tolerations" {
  description = "Tolerations of the sandbox pods for the sandbox pool's taints (chart tolerations). A RuntimeClass with scheduling.tolerations adds them as well; a duplicate is harmless. Null attributes are dropped."
  type = list(object({
    key      = optional(string)
    operator = optional(string, "Equal")
    value    = optional(string)
    effect   = optional(string)
  }))
  default = [{
    key    = "reducto.ai/sandbox"
    value  = "true"
    effect = "NoSchedule"
  }]

  validation {
    condition = alltrue([
      for t in var.sandbox_tolerations :
      contains(["Equal", "Exists"], t.operator) &&
      (t.effect == null || contains(["NoSchedule", "PreferNoSchedule", "NoExecute"], t.effect)) &&
      (t.operator == "Equal" || t.value == null)
    ])
    error_message = "Each toleration needs operator Equal or Exists (Exists takes no value) and an effect of NoSchedule, PreferNoSchedule, NoExecute, or null."
  }
}

variable "pss_version" {
  description = "Pod Security Standards version pinned on the controller and sandbox namespaces (latest, or a minor such as v1.33)."
  type        = string
  default     = "latest"

  validation {
    condition     = can(regex("^(latest|v[0-9]+\\.[0-9]+)$", var.pss_version))
    error_message = "pss_version must be latest or a Kubernetes minor version such as v1.33."
  }
}

variable "denied_egress_policy_resources" {
  description = "Extra policy kinds that are refused in the sandbox namespace outright, because they can open egress that the namespaced NetworkPolicy check cannot see. Cloud- or CNI-specific, so empty by default. Examples: GKE FQDN network policy { api_group = \"networking.gke.io\", resource = \"fqdnnetworkpolicies\" }; Cilium { api_group = \"cilium.io\", resource = \"ciliumnetworkpolicies\" }. Kubernetes NetworkPolicies are always checked (no egress rule allowed)."
  type = list(object({
    api_group = string
    resource  = string
  }))
  default = []

  validation {
    condition = alltrue([
      for r in var.denied_egress_policy_resources :
      can(regex("^[a-z0-9]([-a-z0-9.]*[a-z0-9])?$", r.api_group)) &&
      can(regex("^[a-z][a-z0-9]*$", r.resource)) &&
      r.api_group != "networking.k8s.io"
    ])
    error_message = "Each entry needs a lowercase API group (not networking.k8s.io, which is always checked) and a lowercase plural resource name."
  }
}

################################################################################
# Controller
################################################################################

variable "controller_node_selector" {
  description = "nodeSelector of the agent-sandbox controller Deployment, normally the system node pool (e.g. { \"worker-type\" = \"system\" } on the AWS root). Empty: no selector; the sandbox pool's taints still keep the controller off sandbox nodes."
  type        = map(string)
  default     = {}
}

variable "controller_tolerations" {
  description = "Tolerations of the agent-sandbox controller Deployment for the system pool's taints (e.g. CriticalAddonsOnly Exists NoSchedule). Never tolerate the sandbox pool's taint here. Null attributes are dropped."
  type = list(object({
    key      = optional(string)
    operator = optional(string, "Equal")
    value    = optional(string)
    effect   = optional(string)
  }))
  default = []

  validation {
    condition = alltrue([
      for t in var.controller_tolerations :
      contains(["Equal", "Exists"], t.operator) &&
      (t.effect == null || contains(["NoSchedule", "PreferNoSchedule", "NoExecute"], t.effect)) &&
      (t.operator == "Equal" || t.value == null)
    ])
    error_message = "Each toleration needs operator Equal or Exists (Exists takes no value) and an effect of NoSchedule, PreferNoSchedule, NoExecute, or null."
  }
}

################################################################################
# Installer RBAC
################################################################################

variable "installer_subjects" {
  description = "RBAC subjects (the identity that runs `helm install`) granted the sandbox-namespace rights the chart needs: Role/RoleBinding/Secret/NetworkPolicy/SandboxTemplate/SandboxWarmPool write, the verbs the chart's agent-service Role grants, and get on the sandbox RuntimeClass. Empty: none (the installer is cluster-admin). Rights in the release namespace are not covered here."
  type = list(object({
    kind      = string
    name      = string
    namespace = optional(string)
  }))
  default = []

  validation {
    condition = alltrue([
      for s in var.installer_subjects :
      contains(["User", "Group", "ServiceAccount"], s.kind) &&
      (s.kind == "ServiceAccount") == (s.namespace != null)
    ])
    error_message = "Each installer subject needs kind User, Group, or ServiceAccount; a ServiceAccount needs a namespace, and only a ServiceAccount takes one."
  }
}
