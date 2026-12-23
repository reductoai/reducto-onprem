resource "random_pet" "name_prefix" {
  prefix = var.name
  length = 1
}

resource "azurerm_private_dns_zone" "postgres" {
  name                = "${random_pet.name_prefix.id}.postgres.database.azure.com"
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_private_dns_zone_virtual_network_link" "postgres" {
  name                  = "${var.name}-pg-vnet-link"
  private_dns_zone_name = azurerm_private_dns_zone.postgres.name
  resource_group_name   = azurerm_resource_group.main.name
  virtual_network_id    = azurerm_virtual_network.main.id
}

resource "azurerm_private_dns_zone" "reducto" {
  name                = var.private_dns_zone_name
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_private_dns_zone_virtual_network_link" "reducto" {
  name                  = "${var.name}-onprem-vnet-link"
  private_dns_zone_name = azurerm_private_dns_zone.reducto.name
  resource_group_name   = azurerm_resource_group.main.name
  virtual_network_id    = azurerm_virtual_network.main.id
  registration_enabled  = false
}
