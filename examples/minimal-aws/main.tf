module "reducto" {
  source = "../../terraform/aws"

  region       = var.region
  cluster_name = var.cluster_name
  tags         = var.tags

  reducto_host               = var.reducto_host
  reducto_helm_repo_username = var.reducto_helm_repo_username
  reducto_helm_repo_password = var.reducto_helm_repo_password
  cloudflare_api_token       = var.cloudflare_api_token
  slack_webhook_url          = var.slack_webhook_url

  db_deletion_protection = false
}
