# State moves for deployments adopted from the legacy reducto-onprem-azure root
# (baseline 4e398a3). docs/legacy-parity.md lists every renamed address.
#
# scripts/migrate/azure.sh first splits the legacy state: the Kubernetes and
# Private Link resources go to the azure-platform state, the rest stays here
# under their legacy addresses, and these blocks rename them. A moved block does
# nothing when its source address isn't in state, so fresh installs are
# unaffected.

moved {
  from = azurerm_private_dns_zone.onprem
  to   = azurerm_private_dns_zone.reducto
}

moved {
  from = azurerm_private_dns_zone_virtual_network_link.onprem
  to   = azurerm_private_dns_zone_virtual_network_link.reducto
}

moved {
  from = random_password.administrator_password
  to   = random_password.administrator
}

moved {
  from = azurerm_postgresql_flexible_server_configuration.pgbouncer_enabled
  to   = azurerm_postgresql_flexible_server_configuration.pgbouncer
}
