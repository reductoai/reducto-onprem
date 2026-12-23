module "infrastructure" {
  source = "../../terraform/azure-infrastructure"

  subscription_id = var.subscription_id

  cluster_endpoint_public_access_cidrs = var.cluster_endpoint_public_access_cidrs
  postgres_high_availability_mode      = ""
  storage_account_replication_type     = "LRS"
  reducto_node_pool_min_count          = 2
  protect_data_resources               = false
}
