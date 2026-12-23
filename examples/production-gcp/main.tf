module "reducto" {
  source = "../../terraform/gcp"

  project_id                 = var.project_id
  reducto_host               = var.reducto_host
  reducto_helm_repo_username = var.reducto_helm_repo_username
  reducto_helm_repo_password = var.reducto_helm_repo_password

  cloudflare_api_token = var.cloudflare_api_token
  slack_webhook_url    = var.slack_webhook_url

  # Production example opts into managed TLS; provide the Cloudflare token
  # before applying. Keep the default GKE-managed internal Ingress: DNS01
  # validation is controller-agnostic, and the generated certificate Secret
  # is consumed by that same Ingress.
  enable_cert_manager  = true
  enable_ingress_nginx = false

  # Lock the control plane to your egress.
  control_plane_allowed_cidrs = var.control_plane_allowed_cidrs

  # Full observability stack.
  datadog_api_key       = var.datadog_api_key
  enable_prometheus     = true
  enable_otel_collector = true
  otel_host             = var.otel_host
  otel_auth_token       = var.otel_auth_token

  # GPU + vLLM on H100.
  enable_gpu_node_pool        = true
  gpu_machine_type            = "a3-highgpu-8g"
  gpu_accelerator_type        = "nvidia-h100-80gb"
  gpu_accelerator_count       = 8
  gpu_arch                    = "NVIDIAH100"
  enable_nvidia_device_plugin = true
  enable_vllm_stack           = true
  vllm_stack_hf_token         = var.vllm_stack_hf_token

  deletion_protection = true

  # Private, authenticated, TLS-enabled Memorystore for Redis. This also
  # disables the chart's bundled Redis deployment.
  enable_managed_redis         = var.enable_managed_redis
  managed_redis_tier           = var.managed_redis_tier
  managed_redis_memory_size_gb = var.managed_redis_memory_size_gb

  # Agent-service sandbox (GKE Sandbox node pool + controller). Dataplane
  # V2 is set at cluster creation only: turning it on later replaces the
  # cluster. The application settings go in reducto_extra_values_files.
  enable_dataplane_v2  = var.enable_dataplane_v2
  enable_agent_sandbox = var.enable_agent_sandbox
}
