resource "azurerm_cognitive_account" "reducto" {
  name                = "${var.name}-vision"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  kind                = "ComputerVision"
  sku_name            = "S1"

  custom_subdomain_name         = "${random_pet.name_prefix.id}-reducto"
  public_network_access_enabled = true

  network_acls {
    default_action = "Deny"
    virtual_network_rules {
      subnet_id = azurerm_subnet.aks.id
    }
  }
}
