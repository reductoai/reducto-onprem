output "reducto_host" {
  description = "Private hostname configured for the Reducto ingress."
  value       = var.infrastructure.reducto_host
}

output "reducto_private_link_service_alias" {
  description = "Alias clients use to request a Private Endpoint connection."
  value       = var.enable_private_link_service ? azurerm_private_link_service.reducto[0].alias : null
}

output "agent_sandbox" {
  description = "Agent sandbox namespace, RuntimeClass, and controller version when enable_agent_sandbox is true; null otherwise."
  value = one([for sandbox in module.agent_sandbox : {
    sandbox_namespace    = sandbox.sandbox_namespace
    runtime_class_name   = sandbox.runtime_class_name
    controller_namespace = sandbox.controller_namespace
    controller_version   = sandbox.agent_sandbox_controller_version
  }])
}
