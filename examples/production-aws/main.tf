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

  # Production example opts into public bootstrap access and managed TLS;
  # replace the example CIDR and provide the Cloudflare token before applying.
  cluster_endpoint_public_access = true
  enable_cert_manager            = true

  # Lock the EKS endpoint to your egress.
  cluster_endpoint_public_access_cidrs = var.cluster_endpoint_public_access_cidrs

  datadog_api_key = var.datadog_api_key

  enable_otel_collector = true
  otel_host             = var.otel_host
  otel_auth_token       = var.otel_auth_token
  otel_datadog_api_key  = var.otel_datadog_api_key

  # GPU + vLLM.
  enable_gpu_managed_node_group = true
  enable_nvidia_device_plugin   = true
  enable_vllm_stack             = true
  vllm_stack_hf_token           = var.vllm_stack_hf_token

  db_deletion_protection = true

  # Agent-service sandbox (gVisor sandbox nodes + controller). Needs the
  # internal gVisor AMI. The application settings go in
  # reducto_extra_values_files.
  enable_agent_sandbox = var.enable_agent_sandbox
  sandbox_ami_id       = var.sandbox_ami_id
}
