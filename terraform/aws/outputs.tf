output "vpc_id" {
  description = "ID of the VPC."
  value       = module.vpc.vpc_id
}

output "private_subnets" {
  description = "IDs of the private subnets."
  value       = module.vpc.private_subnets
}

output "public_subnets" {
  description = "IDs of the public subnets."
  value       = module.vpc.public_subnets
}

output "cluster_name" {
  description = "EKS cluster name."
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "EKS control plane endpoint."
  value       = module.eks.cluster_endpoint
}

output "cluster_security_group_id" {
  description = "Security group attached to the EKS cluster."
  value       = module.eks.cluster_security_group_id
}

output "oidc_provider_arn" {
  description = "OIDC provider ARN."
  value       = module.eks.oidc_provider_arn
}

output "cluster_certificate_authority_data" {
  description = "EKS cluster CA bundle."
  value       = module.eks.cluster_certificate_authority_data
  sensitive   = true
}

output "configure_kubectl" {
  description = "Command to configure kubectl for the EKS cluster."
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
}

output "db_instance_endpoint" {
  description = "Connection endpoint for the RDS instance."
  value       = module.rds.db_instance_endpoint
}

output "db_instance_name" {
  description = "RDS database identifier."
  value       = module.rds.db_instance_identifier
}

output "db_proxy_endpoint" {
  description = "RDS Proxy endpoint."
  value       = module.rds_proxy.proxy_endpoint
}

output "db_proxy_arn" {
  description = "RDS Proxy ARN."
  value       = module.rds_proxy.proxy_arn
}

output "s3_bucket_name" {
  description = "Reducto storage S3 bucket name."
  value       = aws_s3_bucket.reducto_storage.id
}

output "s3_bucket_arn" {
  description = "Reducto storage S3 bucket ARN."
  value       = aws_s3_bucket.reducto_storage.arn
}

output "elasticache_primary_endpoint" {
  description = "Primary endpoint for the managed Valkey replication group, or null when ElastiCache is disabled."
  value       = var.enable_elasticache ? aws_elasticache_replication_group.reducto[0].primary_endpoint_address : null
}

output "reducto_host" {
  description = "Hostname where Reducto is reachable."
  value       = var.reducto_host
}

output "reducto_iam_role_arn" {
  description = "IAM role ARN for the Reducto service account."
  value       = aws_iam_role.reducto.arn
}

output "region" {
  description = "AWS region."
  value       = var.region
}

output "agent_sandbox" {
  description = "Agent-service sandbox: node provisioner, AMI and its owner, namespace, controller version, and the agentService.sandboxProviders.k8sAgentSandbox values Terraform passes to the chart. Null when enable_agent_sandbox is false."
  value = var.enable_agent_sandbox ? {
    node_provisioner         = var.sandbox_node_provisioner
    ami_id                   = var.sandbox_ami_id
    ami_owner_id             = local.sandbox_ami_owner
    namespace                = module.agent_sandbox[0].sandbox_namespace
    controller_version       = module.agent_sandbox[0].agent_sandbox_controller_version
    k8s_agent_sandbox_values = yamldecode(local.agent_sandbox_chart_values).agentService.sandboxProviders.k8sAgentSandbox
  } : null
}
