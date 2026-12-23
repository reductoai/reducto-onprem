resource "azurerm_storage_account" "main" {
  # Storage account names permit only lowercase alphanumerics. The compact
  # prefix is identical to var.name for existing hyphen-free deployments.
  name                     = substr("${local.azure_compact_name}store", 0, 24)
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = var.storage_account_replication_type
  min_tls_version          = "TLS1_2"

  public_network_access_enabled   = true
  shared_access_key_enabled       = true
  allow_nested_items_to_be_public = false
}

resource "azurerm_storage_container" "reducto" {
  name                  = "${var.name}store"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}
