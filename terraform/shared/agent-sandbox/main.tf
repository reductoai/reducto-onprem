# Cloud-neutral Kubernetes prerequisites of the on-prem agent-service
# sandbox. The cloud roots
# call this module after they have created the sandbox node pool and made the
# sandbox RuntimeClass available; it creates no cloud resources.
#
#   controller.tf      kubernetes-sigs/agent-sandbox v1.0.9 (--extensions) +
#                      CRDs, agent-sandbox-system (PSS restricted), the
#                      controller's namespaced write Role, its pod-create VAP
#   namespace.tf       sandbox namespace (PSS restricted) + deny-all with ZERO
#                      egress (no DNS)
#   admission.tf       ValidatingAdmissionPolicies: sandbox RuntimeClass, no SA
#                      token, sandbox pool nodeSelector, no host namespaces;
#                      Unmanaged SandboxTemplates; no egress rule
#   installer-rbac.tf  optional least-privilege RBAC for the helm installer
#
# Left to the cloud root: the sandbox node pool (labels, taints, runtime), the
# RuntimeClass where the platform does not ship one, workload identity for the
# worker's object storage, and any CNI- or VPC-level egress backstop.
#
# Ownership split with the Reducto chart (installed with
# agentService.sandboxProviders.k8sAgentSandbox from the
# k8s_agent_sandbox_values output, networkPolicy.createDenyAll = false):
# Terraform owns the namespace, its deny-all, and every cluster-scoped object;
# the chart owns the ingress policy (8080/9090 from the agent-service pods
# only), the agent-service Role/RoleBinding, the SandboxTemplate /
# SandboxWarmPool, and the token Secrets.

# Ordering gate for every Kubernetes object (see var.cluster_ready).
resource "terraform_data" "cluster_ready" {
  input = var.cluster_ready
}

locals {
  controller_namespace = "agent-sandbox-system"
  # The zero-egress policy of the sandbox namespace (namespace.tf). The admission
  # policy agent-sandbox-deny-all-locked protects it by this name (admission.tf).
  deny_all_name      = "deny-all"
  controller_version = "v1.0.9"

  pss_restricted_labels = {
    "pod-security.kubernetes.io/enforce"         = "restricted"
    "pod-security.kubernetes.io/enforce-version" = var.pss_version
    "pod-security.kubernetes.io/audit"           = "restricted"
    "pod-security.kubernetes.io/audit-version"   = var.pss_version
    "pod-security.kubernetes.io/warn"            = "restricted"
    "pod-security.kubernetes.io/warn-version"    = var.pss_version
  }

  # Optional attributes left null are dropped, so the rendered objects and the
  # chart values carry only what was set.
  sandbox_tolerations = [
    for t in var.sandbox_tolerations : { for k, v in t : k => v if v != null }
  ]
  controller_tolerations = [
    for t in var.controller_tolerations : { for k, v in t : k => v if v != null }
  ]
}
