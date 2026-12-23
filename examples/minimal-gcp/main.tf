module "reducto" {
  source = "../../terraform/gcp"

  project_id                 = var.project_id
  reducto_host               = var.reducto_host
  reducto_helm_repo_username = var.reducto_helm_repo_username
  reducto_helm_repo_password = var.reducto_helm_repo_password

  # Keep deletion protection off on the minimal example so destroy is clean.
  deletion_protection = false

  # Opt in for Redis-backed workloads. BASIC minimizes disposable test cost;
  # production deployments should keep the STANDARD_HA default.
  enable_managed_redis         = var.enable_managed_redis
  managed_redis_tier           = "BASIC"
  managed_redis_memory_size_gb = 1
}
