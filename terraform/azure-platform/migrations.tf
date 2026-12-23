# State moves for deployments adopted from the legacy reducto-onprem-azure root
# (baseline 4e398a3). scripts/migrate/azure.sh moves these resources from the
# legacy state into this root's state under their legacy addresses; these
# blocks rename them. A moved block does nothing when its source address isn't
# in state, so fresh installs are unaffected.

moved {
  from = kubectl_manifest.nginx-ingress-controller
  to   = kubectl_manifest.nginx_ingress_controller
}

moved {
  from = helm_release.reducto
  to   = module.reducto.helm_release.reducto
}

moved {
  from = azurerm_private_link_service.reducto
  to   = azurerm_private_link_service.reducto[0]
}

# The reducto namespace the legacy Helm release created isn't imported here:
# a static import block fails a fresh install, where the namespace doesn't
# exist yet. scripts/migrate/azure.sh adds the import for the migration plan
# only.
