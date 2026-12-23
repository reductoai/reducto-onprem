data "external" "internal_load_balancer_frontend" {
  count = var.enable_private_link_service && var.internal_load_balancer_frontend_id == null ? 1 : 0

  program = ["${path.module}/../../scripts/wait-for-azure-lb.sh"]
  query = {
    subscription_id = var.infrastructure.subscription_id
    resource_group  = var.infrastructure.cluster_node_resource_group
    load_balancer   = var.internal_load_balancer_name
    frontend_name   = var.internal_load_balancer_frontend_name == null ? "" : var.internal_load_balancer_frontend_name
    timeout_seconds = tostring(var.load_balancer_readiness_timeout)
  }

  depends_on = [
    kubectl_manifest.nginx_ingress_controller,
  ]
}

# Retain the legacy/current data-source address while using the external
# readiness gate to avoid racing the asynchronously-created AKS load balancer.
data "azurerm_lb" "kubernetes_internal" {
  count = var.enable_private_link_service && var.internal_load_balancer_frontend_id == null ? 1 : 0

  # Sourcing the name from the readiness result keeps this lookup deferred
  # until the ingress controller has created the asynchronous AKS load balancer.
  name                = data.external.internal_load_balancer_frontend[0].result.load_balancer_name
  resource_group_name = var.infrastructure.cluster_node_resource_group

  depends_on = [data.external.internal_load_balancer_frontend]
}

locals {
  internal_load_balancer_frontend_id = !var.enable_private_link_service ? null : coalesce(
    var.internal_load_balancer_frontend_id,
    try(one([
      for frontend in data.azurerm_lb.kubernetes_internal[0].frontend_ip_configuration : frontend.id
      if frontend.id == data.external.internal_load_balancer_frontend[0].result.id
    ]), null),
  )
}

resource "azurerm_private_link_service" "reducto" {
  count = var.enable_private_link_service ? 1 : 0

  name                = "${var.infrastructure.name}service"
  location            = var.infrastructure.location
  resource_group_name = var.infrastructure.resource_group_name

  auto_approval_subscription_ids = [var.infrastructure.subscription_id]
  visibility_subscription_ids    = [var.infrastructure.subscription_id]
  load_balancer_frontend_ip_configuration_ids = [
    local.internal_load_balancer_frontend_id,
  ]

  nat_ip_configuration {
    name      = "${var.infrastructure.name}natip"
    primary   = true
    subnet_id = var.infrastructure.aks_subnet_id
  }
}
