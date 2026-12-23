output "cluster_name" {
  description = "GKE cluster name."
  value       = module.gke.name
}

output "cluster_endpoint" {
  description = "GKE endpoint."
  value       = module.gke.endpoint
  sensitive   = true
}

output "bucket_name" {
  description = "Private GCS bucket name."
  value       = google_storage_bucket.private_bucket.name
}

output "bucket_url" {
  description = "Private GCS bucket URL."
  value       = google_storage_bucket.private_bucket.url
}

output "google_access_key_id" {
  description = "S3-compatible access key ID for the bucket."
  value       = google_storage_hmac_key.s3_compatible_key.access_id
  sensitive   = true
}

output "google_secret_access_key" {
  description = "S3-compatible secret access key for the bucket."
  value       = google_storage_hmac_key.s3_compatible_key.secret
  sensitive   = true
}

output "database_url" {
  description = "Cloud SQL Postgres connection URL."
  value       = local.database_url
  sensitive   = true
}

output "managed_redis_endpoint" {
  description = "Private endpoint for Memorystore, or null when managed Redis is disabled."
  value = var.enable_managed_redis ? {
    host = google_redis_instance.reducto[0].host
    port = google_redis_instance.reducto[0].port
  } : null
}

output "managed_redis_ca_certificate" {
  description = "Memorystore's private CA bundle, or null when managed Redis is disabled. Public certificate material, not a credential: use it to verify the instance out of band, for example with openssl or redis-cli during a migration rehearsal."
  value = var.enable_managed_redis ? join(
    "\n",
    [for ca in google_redis_instance.reducto[0].server_ca_certs : ca.cert],
  ) : null
}

output "service_account_key" {
  description = "Key for the Reducto GCP service account."
  value       = local.service_account_key
  sensitive   = true
}

output "vpc_network_name" {
  description = "VPC network that was created."
  value       = module.network.network_name
}

output "reducto_namespace" {
  description = "Kubernetes namespace Reducto was installed into."
  value       = module.reducto.namespace
}

output "agent_sandbox" {
  description = "Agent-service sandbox: node pool, pod range, namespace, and the agentService.sandboxProviders.k8sAgentSandbox values Terraform passes to the chart. Null when enable_agent_sandbox is false."
  value = var.enable_agent_sandbox ? {
    node_pool_name             = google_container_node_pool.agent_sandbox[0].name
    node_service_account_email = google_service_account.agent_sandbox_node[0].email
    pods_cidr                  = var.agent_sandbox_pods_cidr
    namespace                  = module.agent_sandbox[0].sandbox_namespace
    controller_version         = module.agent_sandbox[0].agent_sandbox_controller_version
    k8s_agent_sandbox_values   = yamldecode(local.agent_sandbox_chart_values).agentService.sandboxProviders.k8sAgentSandbox
  } : null
}
