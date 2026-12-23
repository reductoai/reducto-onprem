output "platform_config" {
  description = "Non-secret Azure infrastructure values required by the platform stage."
  value = {
    name                         = var.name
    subscription_id              = var.subscription_id
    location                     = azurerm_resource_group.main.location
    resource_group_name          = azurerm_resource_group.main.name
    resource_group_id            = azurerm_resource_group.main.id
    cluster_name                 = azurerm_kubernetes_cluster.main.name
    cluster_id                   = azurerm_kubernetes_cluster.main.id
    cluster_node_resource_group  = azurerm_kubernetes_cluster.main.node_resource_group
    virtual_network_id           = azurerm_virtual_network.main.id
    aks_subnet_id                = azurerm_subnet.aks.id
    aks_subnet_name              = azurerm_subnet.aks.name
    private_dns_zone_id          = azurerm_private_dns_zone.reducto.id
    private_dns_zone_name        = azurerm_private_dns_zone.reducto.name
    reducto_host                 = "${var.reducto_api_subdomain}.${azurerm_private_dns_zone.reducto.name}"
    postgres_fqdn                = azurerm_postgresql_flexible_server.main.fqdn
    postgres_administrator_login = local.database_admin_username
    postgres_port                = local.database_port
    postgres_database_name       = azurerm_postgresql_flexible_server_database.reducto.name
    storage_account_name         = azurerm_storage_account.main.name
    storage_container_name       = azurerm_storage_container.reducto.name
    vision_endpoint              = azurerm_cognitive_account.reducto.endpoint
    managed_redis_enabled        = var.enable_managed_redis

    # Null unless enable_agent_sandbox. The platform stage's agent sandbox
    # (RuntimeClass, shared module, chart values) reads it.
    agent_sandbox = var.enable_agent_sandbox ? {
      node_pool_id   = azurerm_kubernetes_cluster_node_pool.sandbox[0].id
      node_labels    = local.agent_sandbox_node_labels
      node_taint     = local.agent_sandbox_node_taint
      network_policy = azurerm_kubernetes_cluster.main.network_profile[0].network_policy
    } : null
  }
}

output "platform_secrets" {
  description = "Sensitive Azure credentials and connection values required by the platform stage. Protect both infrastructure and platform state backends accordingly."
  sensitive   = true
  value = {
    database_url               = local.database_url
    storage_connection_string  = azurerm_storage_account.main.primary_connection_string
    storage_primary_access_key = azurerm_storage_account.main.primary_access_key
    vision_primary_access_key  = azurerm_cognitive_account.reducto.primary_access_key
    redis_url                  = local.managed_redis_url
  }
}
