# State moves for deployments adopted from the legacy reducto-onprem-gcp root
# (baseline cad4131). docs/legacy-parity.md lists every renamed address.
#
# A moved or removed block does nothing when its source address isn't in
# state, so fresh installs and existing onprem-infra deployments are
# unaffected. scripts/migrate/gcp.sh writes the inputs these moves depend on
# (for example enable_ingress_nginx = false for the BackendConfig) before the
# first plan.

moved {
  from = module.cloud-nat
  to   = module.cloud_nat
}

moved {
  from = google_service_account.service_account
  to   = google_service_account.reducto
}

moved {
  from = google_service_account_key.service_account_key
  to   = google_service_account_key.reducto
}

moved {
  from = helm_release.keda
  to   = module.addon_keda.helm_release.keda[0]
}

moved {
  from = kubectl_manifest.namespace
  to   = module.reducto.kubectl_manifest.namespace
}

moved {
  from = helm_release.reducto
  to   = module.reducto.helm_release.reducto
}

moved {
  from = kubectl_manifest.backend_config
  to   = module.reducto.kubectl_manifest.backend_config[0]
}

moved {
  from = kubectl_manifest.redis_ca
  to   = module.reducto.kubectl_manifest.redis_ca
}

moved {
  from = kubectl_manifest.datadog_secret
  to   = module.addon_datadog.kubectl_manifest.datadog_secret
}

moved {
  from = helm_release.datadog
  to   = module.addon_datadog.helm_release.datadog
}

# The legacy generator's value is carried over as database_password (the
# helper reads it from state), so Terraform forgets the generator without
# touching the Cloud SQL user. Covers both the historical uncounted address and
# the counted one from reducto-onprem-gcp#29.
removed {
  from = random_string.db_password

  lifecycle {
    destroy = false
  }
}
