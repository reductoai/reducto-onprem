resource "google_redis_instance" "reducto" {
  count = var.enable_managed_redis ? 1 : 0

  project            = var.project_id
  region             = var.region
  name               = "${var.cluster_name}-redis"
  display_name       = "Reducto managed Redis"
  tier               = var.managed_redis_tier
  memory_size_gb     = var.managed_redis_memory_size_gb
  redis_version      = var.managed_redis_version
  auth_enabled       = true
  authorized_network = module.network.network_self_link

  connect_mode            = "PRIVATE_SERVICE_ACCESS"
  transit_encryption_mode = "SERVER_AUTHENTICATION"

  # Reject writes at the memory limit rather than evicting queued work.
  redis_configs = {
    "maxmemory-policy" = "noeviction"
  }

  depends_on = [
    google_project_service.services,
    module.private_service_access,
  ]
}

locals {
  # Owning a Memorystore instance and consuming it are separate decisions.
  # Chart releases without redis.tls.* support must retain the resource in
  # Terraform state without receiving a credential-bearing REDIS_URL.
  managed_redis_consumed = var.enable_managed_redis && local.mount_managed_redis_ca

  # Memorystore issues its server certificate from an instance-specific private
  # CA that no public trust store carries, so the application cannot verify the
  # chain without this bundle. The instance can advertise more than one CA
  # during a rotation; trusting every advertised certificate keeps the old and
  # new anchors valid across the overlap instead of failing mid-rotation.
  managed_redis_ca_cert = local.managed_redis_consumed ? join(
    "\n",
    [for ca in google_redis_instance.reducto[0].server_ca_certs : ca.cert],
  ) : null

  managed_redis_url = local.managed_redis_consumed ? sensitive(format(
    "rediss://default:%s@%s:%d",
    urlencode(google_redis_instance.reducto[0].auth_string),
    google_redis_instance.reducto[0].host,
    google_redis_instance.reducto[0].port,
  )) : null
}
