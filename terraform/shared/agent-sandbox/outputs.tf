output "sandbox_namespace" {
  description = "agentService.sandboxProviders.k8sAgentSandbox.namespace."
  value       = var.sandbox_namespace
  depends_on  = [kubectl_manifest.sandbox_namespace]
}

output "controller_namespace" {
  description = "Namespace of the agent-sandbox controller."
  value       = local.controller_namespace
}

output "runtime_class_name" {
  description = "agentService.sandboxProviders.k8sAgentSandbox.runtimeClassName."
  value       = var.runtime_class_name
}

output "sandbox_node_selector" {
  description = "agentService.sandboxProviders.k8sAgentSandbox.nodeSelector (the labels the admission policy requires)."
  value       = var.sandbox_node_selector
}

output "sandbox_tolerations" {
  description = "agentService.sandboxProviders.k8sAgentSandbox.tolerations, null attributes dropped."
  value       = local.sandbox_tolerations
}

output "k8s_agent_sandbox_values" {
  description = "The cluster-specific part of agentService.sandboxProviders.k8sAgentSandbox. Merge with enabled, warmPools, image, resources, and auth in the values. Depends on every object of this module, so a helm_release that reads it installs only after the controller, CRDs, deny-all, and admission policies exist."
  value = {
    namespace        = var.sandbox_namespace
    runtimeClassName = var.runtime_class_name
    allowRunc        = false
    nodeSelector     = var.sandbox_node_selector
    tolerations      = local.sandbox_tolerations
    networkPolicy = {
      enabled = true
      # Terraform owns the deny-all (namespace.tf).
      createDenyAll = false
    }
  }

  depends_on = [
    kubectl_manifest.extensions,
    kubectl_manifest.controller_workloads_binding,
    kubectl_manifest.controller_pdb,
    kubectl_manifest.sandbox_deny_all,
    kubectl_manifest.sandbox_admission,
    kubectl_manifest.installer_role_binding,
    kubectl_manifest.installer_runtimeclass_reader_binding,
  ]
}

output "agent_sandbox_controller_version" {
  description = "Vendored kubernetes-sigs/agent-sandbox release."
  value       = local.controller_version
}
