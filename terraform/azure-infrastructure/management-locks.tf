resource "azurerm_management_lock" "postgres" {
  count = var.protect_data_resources ? 1 : 0

  name       = "${var.name}-postgres-cannot-delete"
  scope      = azurerm_postgresql_flexible_server.main.id
  lock_level = "CanNotDelete"
  notes      = "Protects the Reducto PostgreSQL server from deletion."
}

resource "azurerm_management_lock" "storage_account" {
  count = var.protect_data_resources ? 1 : 0

  name       = "${var.name}-storage-cannot-delete"
  scope      = azurerm_storage_account.main.id
  lock_level = "CanNotDelete"
  notes      = "Protects the Reducto Storage account from deletion."
}

resource "azurerm_management_lock" "storage_container" {
  count = var.protect_data_resources ? 1 : 0

  name       = "${var.name}-storage-container-cannot-delete"
  scope      = azurerm_storage_container.reducto.id
  lock_level = "CanNotDelete"
  notes      = "Protects the Reducto Storage container from deletion."
}
