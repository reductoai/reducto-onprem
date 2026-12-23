module "infrastructure" {
  source = "../../terraform/azure-infrastructure"

  subscription_id     = var.subscription_id
  name                = var.name
  location            = var.location
  resource_group_name = var.resource_group_name
  kubernetes_version  = var.kubernetes_version

  private_dns_zone_name                = var.private_dns_zone_name
  cluster_endpoint_public_access_cidrs = var.cluster_endpoint_public_access_cidrs

  postgres_high_availability_mode  = "ZoneRedundant"
  storage_account_replication_type = "ZRS"
  default_node_pool_vm_size        = "Standard_D4s_v5"
  default_node_pool_min_count      = 2
}
