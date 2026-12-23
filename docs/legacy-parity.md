# Legacy parity map

This page maps every variable, output, top-level resource and module of the
three legacy installers to the roots in this repository that replace them. Use it
with [Migrate from the legacy Terraform repositories](migrate-from-legacy.md):
that page has the commands; this page says what happens to each legacy item.

## Baselines

| Legacy repository | Baseline | Replaced by |
| --- | --- | --- |
| `reductoai/reducto-onprem-infra` (AWS) | `ebc8f3d` | `terraform/aws` |
| `reductoai/reducto-onprem-gcp` | `cad4131` | `terraform/gcp` |
| `reductoai/reducto-onprem-azure` | `4e398a3` | `terraform/azure-infrastructure`, `terraform/azure-platform` |


## Status values

- **ported**: same name, type and default. No action.
- **renamed**: the address or name changed. Resources and modules need the
  `state mv` (or `moved` block) shown; variables need translating in tfvars.
- **intentionally changed**: same name, but the default or behaviour changed.
  The notes give the value that keeps legacy behaviour during the migration.
- **dropped**: removed from the new roots, with the reason.

Resources inside modules follow their module row. A module whose source or
version changed can still change resources inside it, so check the plan.

## Coverage

Every row is exercised by the copied-state migration rehearsal for its cloud:
the plan must show no destroy or replace beyond documented new features.

## AWS: `reducto-onprem-infra` at `ebc8f3d`

### AWS variables

| Legacy | New root | New name | Status | Migration action / notes |
| --- | --- | --- | --- | --- |
| `cloudflare_api_token` | `aws` | same | intentionally changed | Required in legacy, optional now (default `""`). Legacy always installs cert-manager: keep passing the token with `enable_cert_manager = true`, or the plan destroys cert-manager and the issuers. |
| `cluster_endpoint_public_access` | `aws` | same | intentionally changed | Default `true` → `false`. Set `true` for the migration; make the API private later as a separate change. |
| `cluster_endpoint_public_access_cidrs` | `aws` | same | intentionally changed | Default `["0.0.0.0/0"]` → `[]`. Carry the live legacy CIDRs for the migration. |
| `cluster_name` | `aws` | same | ported |  |
| `datadog_api_key` | `aws` | same | ported |  |
| `datadog_site` | `aws` | same | ported |  |
| `db_deletion_protection` | `aws` | same | ported |  |
| `db_instance_class` | `aws` | same | ported |  |
| `db_multi_az` | `aws` | same | ported |  |
| `db_username` | `aws` | same | ported |  |
| `elasticache_apply_immediately` | `aws` | same | ported |  |
| `elasticache_engine_version` | `aws` | same | ported |  |
| `elasticache_node_type` | `aws` | same | ported |  |
| `elasticache_port` | `aws` | same | ported |  |
| `elasticache_replica_count` | `aws` | same | ported |  |
| `elasticache_snapshot_retention_limit` | `aws` | same | ported |  |
| `enable_elasticache` | `aws` | same | ported |  |
| `enable_gpu_managed_node_group` | `aws` | same | ported |  |
| `enable_nvidia_device_plugin` | `aws` | same | ported |  |
| `enable_otel_collector` | `aws` | same | ported |  |
| `enable_reducto` | `aws` | same | ported |  |
| `enable_vllm_stack` | `aws` | same | ported |  |
| `helm_release_timeout` | `aws` | same | ported |  |
| `otel_auth_token` | `aws` | same | ported |  |
| `otel_datadog_api_key` | `aws` | same | intentionally changed | Default `"admin"` → `""`. The new root rejects an enabled collector without a real key: supply the existing key when OpenTelemetry is enabled. |
| `otel_host` | `aws` | same | ported |  |
| `private_subnets` | `aws` | same | ported |  |
| `public_subnets` | `aws` | same | ported |  |
| `reducto_extra_values_files` | `aws` | same | ported |  |
| `reducto_helm_chart` | `aws` | same | ported |  |
| `reducto_helm_chart_version` | `aws` | same | intentionally changed | Default `1.12.6` → `null` (use `helm/reducto-values/CHART_VERSION`). The migration helper pins the chart the legacy release runs; upgrade it later as its own plan. |
| `reducto_helm_repo_password` | `aws` | same | ported |  |
| `reducto_helm_repo_username` | `aws` | same | ported |  |
| `reducto_host` | `aws` | same | ported |  |
| `region` | `aws` | same | ported |  |
| `slack_webhook_url` | `aws` | same | intentionally changed | Required in legacy, optional now (default `""`). Keep passing the existing webhook to keep Slack alerts. |
| `tags` | `aws` | same | ported |  |
| `vllm_stack_hf_token` | `aws` | same | ported |  |
| `vpc_cidr` | `aws` | same | ported |  |

### AWS outputs

| Legacy | New root | New name | Status | Migration action / notes |
| --- | --- | --- | --- | --- |
| `cluster_certificate_authority_data` | `aws` | same | ported |  |
| `cluster_endpoint` | `aws` | same | ported |  |
| `cluster_name` | `aws` | same | ported |  |
| `cluster_security_group_id` | `aws` | same | ported |  |
| `configure_kubectl` | `aws` | same | ported |  |
| `db_instance_endpoint` | `aws` | same | ported |  |
| `db_instance_name` | `aws` | same | ported |  |
| `db_proxy_arn` | `aws` | same | ported |  |
| `db_proxy_endpoint` | `aws` | same | ported |  |
| `elasticache_primary_endpoint` | `aws` | same | ported |  |
| `oidc_provider_arn` | `aws` | same | ported |  |
| `private_subnets` | `aws` | same | ported |  |
| `public_subnets` | `aws` | same | ported |  |
| `reducto_host` | `aws` | same | ported |  |
| `reducto_iam_role_arn` | `aws` | same | ported |  |
| `region` | `aws` | same | ported |  |
| `s3_bucket_arn` | `aws` | same | ported |  |
| `s3_bucket_name` | `aws` | same | ported |  |
| `vpc_id` | `aws` | same | ported |  |

### AWS resources

| Legacy | New root | New name | Status | Migration action / notes |
| --- | --- | --- | --- | --- |
| `aws_db_subnet_group.default` | `aws` | same | ported |  |
| `aws_elasticache_parameter_group.reducto` | `aws` | same | ported |  |
| `aws_elasticache_replication_group.reducto` | `aws` | same | ported |  |
| `aws_elasticache_subnet_group.reducto` | `aws` | same | ported |  |
| `aws_iam_role.rds_enhanced_monitoring` | `aws` | same | ported |  |
| `aws_iam_role.reducto` | `aws` | same | ported |  |
| `aws_iam_role_policy.reducto` | `aws` | same | ported |  |
| `aws_iam_role_policy_attachment.rds_enhanced_monitoring` | `aws` | same | ported |  |
| `aws_s3_bucket.reducto_storage` | `aws` | same | ported |  |
| `aws_s3_bucket_lifecycle_configuration.reducto_storage_lifecycle` | `aws` | same | ported |  |
| `aws_s3_bucket_public_access_block.reducto_storage_public_access_block` | `aws` | same | ported |  |
| `aws_secretsmanager_secret.superuser` | `aws` | same | ported |  |
| `aws_secretsmanager_secret_version.superuser` | `aws` | same | ported |  |
| `aws_security_group.reducto_elasticache` | `aws` | same | intentionally changed | Egress narrowed from all outbound to TCP 6379 between the cache nodes (Valkey replication). Applied in place; found in the AWS migration test. |
| `aws_security_group_rule.allow_all_cluster_and_nodes_traffic` | `aws` | same | ported |  |
| `aws_security_group_rule.allow_all_cluster_and_nodes_traffic_ingress` | `aws` | same | ported |  |
| `aws_security_group_rule.allow_all_intra_node_traffic` | `aws` | same | ported |  |
| `aws_security_group_rule.allow_eks_cluster_access_from_vpc` | `aws` | same | ported |  |
| `aws_security_group_rule.webhook_admission_inbound` | `aws` | same | ported |  |
| `aws_security_group_rule.webhook_admission_outbound` | `aws` | same | ported |  |
| `helm_release.aws_load_balancer_controller` | `aws` | same | ported |  |
| `helm_release.cert_manager` | `aws` | `helm_release.cert_manager[0]` | renamed | Same name, now count-indexed. `state mv` to `[0]` if the add-on stays enabled. |
| `helm_release.datadog` | `aws` | `module.addon_datadog.helm_release.datadog[0]` | renamed | `state mv` when Datadog is enabled. |
| `helm_release.ingress_nginx` | `aws` | `helm_release.ingress_nginx[0]` | renamed | Same name, now count-indexed. `state mv` to `[0]` if the add-on stays enabled. |
| `helm_release.karpenter` | `aws` | same | ported |  |
| `helm_release.karpenter-crd` | `aws` | `helm_release.karpenter_crd` | renamed | `state mv`. |
| `helm_release.keda` | `aws` | `module.addon_keda.helm_release.keda[0]` | renamed | `state mv`. |
| `helm_release.kube_prometheus_stack` | `aws` | `helm_release.kube_prometheus_stack[0]` | renamed | Same name, now count-indexed. `state mv` to `[0]` if the add-on stays enabled. |
| `helm_release.nvidia_device_plugin` | `aws` | same | ported |  |
| `helm_release.opentelemetry_collector` | `aws` | same | ported |  |
| `helm_release.prometheus_crds` | `aws` | `helm_release.prometheus_crds[0]` | renamed | Same name, now count-indexed. `state mv` to `[0]` if the add-on stays enabled. |
| `helm_release.reducto` | `aws` | `module.reducto[0].helm_release.reducto` | renamed | `state mv` (runbook: AWS address moves). |
| `helm_release.telegraf` | `aws` | `helm_release.telegraf[0]` | renamed | Same name, now count-indexed. `state mv` to `[0]` if the add-on stays enabled. |
| `helm_release.vllm_stack` | `aws` | same | ported |  |
| `kubectl_manifest.cloudflare_api_secret` | `aws` | `kubectl_manifest.cloudflare_api_secret[0]` | renamed | Same name, now count-indexed. `state mv` to `[0]` if the add-on stays enabled. |
| `kubectl_manifest.cluster_issuer` | `aws` | `kubectl_manifest.cluster_issuer[0]` | renamed | Same name, now count-indexed. `state mv` to `[0]` if the add-on stays enabled. |
| `kubectl_manifest.cluster_issuer_staging` | `aws` | `kubectl_manifest.cluster_issuer_staging[0]` | renamed | Same name, now count-indexed. `state mv` to `[0]` if the add-on stays enabled. |
| `kubectl_manifest.cluster_manifests` | `aws` | same | ported |  |
| `kubectl_manifest.datadog_secret` | `aws` | `module.addon_datadog.kubectl_manifest.datadog_secret[0]` | renamed | `state mv` when Datadog is enabled. |
| `kubectl_manifest.karpenter_node_class` | `aws` | same | ported |  |
| `kubectl_manifest.karpenter_node_pool` | `aws` | same | ported |  |
| `kubectl_manifest.monitoring_ns` | `aws` | `kubectl_manifest.monitoring_ns[0]` | renamed | Same name, now count-indexed. `state mv` to `[0]` if the add-on stays enabled. |
| `kubectl_manifest.otel_auth_secret` | `aws` | same | ported |  |
| `kubectl_manifest.otel_datadog_secret` | `aws` | same | ported |  |
| `kubectl_manifest.prometheus_rules` | `aws` | same | ported |  |
| `kubectl_manifest.telegraf` | `aws` | `kubectl_manifest.telegraf_secret[0]` | renamed | `state mv`. |
| `kubectl_manifest.telegraf_sm` | `aws` | `kubectl_manifest.telegraf_service_monitor[0]` | renamed | `state mv`. |
| `kubernetes_secret_v1.hf_token` | `aws` | same | ported |  |
| `random_password.db_password` | `aws` | same | ported |  |
| `random_password.elasticache_auth_token` | `aws` | same | ported |  |
| `random_string.secret_suffix` | `aws` | same | ported |  |

### AWS modules

| Legacy | New root | New name | Status | Migration action / notes |
| --- | --- | --- | --- | --- |
| `ebs_csi_irsa_role` | `aws` | same | ported |  |
| `eks` | `aws` | same | ported |  |
| `karpenter` | `aws` | same | ported |  |
| `load_balancer_controller_irsa_role` | `aws` | same | ported |  |
| `rds` | `aws` | same | ported |  |
| `rds_proxy` | `aws` | same | ported |  |
| `rds_proxy_sg` | `aws` | same | ported | Source/version `terraform-aws-modules/security-group/aws` `5.2` → `terraform-aws-modules/security-group/aws` `5.2.0`. Check the plan for changes inside the module. |
| `rds_sg` | `aws` | same | ported |  |
| `vpc` | `aws` | same | ported |  |
| `vpc_cni_irsa_role` | `aws` | same | ported |  |

### AWS new inputs to set for the migration

The first migration plan needs these values. Most are new inputs; the rest need a value other than their default.

| Input | Root | Value for the migration |
| --- | --- | --- |
| `rds_proxy_security_group_name` | `aws` | `"rds_proxy"`, or AWS replaces the RDS Proxy security group. |
| `enable_ingress_nginx`, `enable_cert_manager`, `enable_prometheus`, `enable_otel_collector` | `aws` | Match what the legacy deployment runs. Legacy always runs cert-manager, so `enable_cert_manager = true`. |
| `enable_elasticache` and the ElastiCache settings | `aws` | `true` plus the legacy engine version, node type, replicas, port and retention, when the legacy deployment has ElastiCache. |

## GCP: `reducto-onprem-gcp` at `cad4131`

### GCP variables

| Legacy | New root | New name | Status | Migration action / notes |
| --- | --- | --- | --- | --- |
| `billing_project_id` | `gcp` | same | ported |  |
| `bucket_name_prefix` | `gcp` | same | ported |  |
| `cluster_name` | `gcp` | same | ported |  |
| `control_plane_allowed_cidrs` | `gcp` | same | intentionally changed | Default `["0.0.0.0/0"]` → `[]`. Carry the live legacy CIDRs for the migration. |
| `database_password` | `gcp` | same | ported |  |
| `datadog_api_key` | `gcp` | same | ported |  |
| `datadog_site` | `gcp` | same | ported |  |
| `db_availability_type` | `gcp` | same | ported |  |
| `db_tier` | `gcp` | same | ported |  |
| `deletion_protection` | `gcp` | same | ported |  |
| `enable_apis` | `gcp` | same | intentionally changed | The default list gains APIs the new root needs (for example `aiplatform.googleapis.com`). No action. |
| `enable_managed_redis` | `gcp` | same | ported |  |
| `extra_node_pools` | `gcp` | same | ported |  |
| `helm_release_timeout` | `gcp` | same | ported |  |
| `managed_redis_memory_size_gb` | `gcp` | same | ported |  |
| `managed_redis_tier` | `gcp` | same | ported |  |
| `managed_redis_version` | `gcp` | same | ported |  |
| `mount_managed_redis_ca` | `gcp` | same | ported |  |
| `network_name` | `gcp` | same | ported |  |
| `pods_cidr` | `gcp` | same | ported |  |
| `pods_cidr_name` | `gcp` | same | ported |  |
| `primary_machine_type` | `gcp` | same | ported |  |
| `project_id` | `gcp` | same | ported |  |
| `reducto_extra_values_files` | `gcp` | same | ported |  |
| `reducto_helm_chart_oci` | `gcp` | same | ported |  |
| `reducto_helm_chart_version` | `gcp` | same | intentionally changed | Default `1.12.6` → `null` (use `CHART_VERSION`). The migration helper pins the chart the legacy release runs; upgrade it later as its own plan. |
| `reducto_helm_repo_password` | `gcp` | same | ported |  |
| `reducto_helm_repo_username` | `gcp` | same | ported |  |
| `reducto_host` | `gcp` | same | ported |  |
| `reducto_service_account_name` | `gcp` | same | ported |  |
| `region` | `gcp` | same | ported |  |
| `regional_proxy_subnet_cidr` | `gcp` | same | ported |  |
| `regional_proxy_subnet_name` | `gcp` | same | ported |  |
| `router_name` | `gcp` | same | ported |  |
| `secondary_machine_type` | `gcp` | same | ported |  |
| `services_cidr` | `gcp` | same | ported |  |
| `services_cidr_name` | `gcp` | same | ported |  |
| `subnet_cidr` | `gcp` | same | ported |  |
| `subnet_name` | `gcp` | same | ported |  |

### GCP outputs

| Legacy | New root | New name | Status | Migration action / notes |
| --- | --- | --- | --- | --- |
| `bucket_name` | `gcp` | same | ported |  |
| `bucket_url` | `gcp` | same | ported |  |
| `database_url` | `gcp` | same | ported |  |
| `google_access_key_id` | `gcp` | same | ported |  |
| `google_secret_access_key` | `gcp` | same | ported |  |
| `redis_host` | `gcp` | `managed_redis_endpoint.host` | renamed | Now the `host` key of the `managed_redis_endpoint` object. Added by reducto-onprem-gcp#29 the same day, so no customer reads it yet. |
| `redis_server_ca_certificate` | `gcp` | `managed_redis_ca_certificate` | renamed | Same value (every advertised CA). Update anything that reads the old name. |
| `redis_url` | `gcp` | none | dropped | Added by reducto-onprem-gcp#29 the same day, so no customer reads it yet. Build it from `managed_redis_endpoint` and the auth string if needed. |
| `service_account_key` | `gcp` | same | ported |  |
| `vpc_network_name` | `gcp` | same | ported |  |

### GCP resources

| Legacy | New root | New name | Status | Migration action / notes |
| --- | --- | --- | --- | --- |
| `google_apikeys_key.vision` | `gcp` | same | ported |  |
| `google_compute_router.router` | `gcp` | same | ported |  |
| `google_project_iam_member.vertex_ai` | `gcp` | same | ported |  |
| `google_project_service.services` | `gcp` | same | ported |  |
| `google_redis_instance.reducto` | `gcp` | same | ported |  |
| `google_service_account.service_account` | `gcp` | `google_service_account.reducto` | renamed | `state mv` (runbook: GCP address moves). |
| `google_service_account_key.service_account_key` | `gcp` | `google_service_account_key.reducto` | renamed | `state mv`. |
| `google_storage_bucket.private_bucket` | `gcp` | same | ported |  |
| `google_storage_bucket_iam_member.gcs_object_admin` | `gcp` | same | ported |  |
| `google_storage_hmac_key.s3_compatible_key` | `gcp` | same | ported |  |
| `helm_release.datadog` | `gcp` | `module.addon_datadog.helm_release.datadog[0]` | renamed | `state mv` when Datadog is enabled. |
| `helm_release.keda` | `gcp` | `module.addon_keda.helm_release.keda[0]` | renamed | `state mv`. |
| `helm_release.reducto` | `gcp` | `module.reducto.helm_release.reducto` | renamed | `state mv`. |
| `kubectl_manifest.backend_config` | `gcp` | `module.reducto.kubectl_manifest.backend_config[0]` | renamed | `state mv` when `enable_ingress_nginx = false`. |
| `kubectl_manifest.datadog_secret` | `gcp` | `module.addon_datadog.kubectl_manifest.datadog_secret[0]` | renamed | `state mv` when Datadog is enabled. |
| `kubectl_manifest.monitoring_ns` | `gcp` | same | ported |  |
| `kubectl_manifest.namespace` | `gcp` | `module.reducto.kubectl_manifest.namespace` | renamed | `state mv`. |
| `kubectl_manifest.redis_ca` | `gcp` | `module.reducto.kubectl_manifest.redis_ca[0]` | renamed | `state mv` when managed Redis is consumed (runbook: GCP address moves). No GCP customer enables managed Redis as of 2026-12-02 (the option shipped in reducto-onprem-gcp#29 on 2026-12-01), so no customer state has this address yet. The move is kept for rehearsals and later adopters. |
| `random_string.api_key_name_suffix` | `gcp` | same | ported |  |
| `random_string.bucket_name_suffix` | `gcp` | same | ported |  |
| `random_string.db_name_suffix` | `gcp` | same | ported |  |
| `random_string.db_password` | `gcp` | none | dropped | Pass the current password as `database_password`, then `state rm 'random_string.db_password[0]'`. |

### GCP modules

| Legacy | New root | New name | Status | Migration action / notes |
| --- | --- | --- | --- | --- |
| `cloud-nat` | `gcp` | `module.cloud_nat` | renamed | `state mv 'module.cloud-nat' 'module.cloud_nat'`. |
| `gke` | `gcp` | same | ported |  |
| `network` | `gcp` | same | ported |  |
| `pg` | `gcp` | same | ported |  |
| `private_service_access` | `gcp` | same | ported |  |

### GCP new inputs to set for the migration

The first migration plan needs these values. Most are new inputs; the rest need a value other than their default.

| Input | Root | Value for the migration |
| --- | --- | --- |
| `database_password` | `gcp` | The current Cloud SQL password from legacy state, kept out of git. |
| `enable_ingress_nginx`, `enable_cert_manager` | `gcp` | `false`, to keep the GCE ingress and `BackendConfig`. |
| `enable_prometheus` and other new add-ons | `gcp` | `false` for the first plan unless they are part of the cutover. |
| `enable_managed_redis` and the Memorystore settings | `gcp` | `true` plus the legacy tier, memory size and version, when the legacy deployment has Memorystore. |

## Azure: `reducto-onprem-azure` at `4e398a3`

### Azure variables

| Legacy | New root | New name | Status | Migration action / notes |
| --- | --- | --- | --- | --- |
| `address_space` | `azure-infrastructure` | same | ported |  |
| `cluster_endpoint_public_access_cidrs` | `azure-infrastructure` | same | intentionally changed | Default `["0.0.0.0/0"]` → `[]`. Carry the live legacy CIDRs for the migration. |
| `default_node_pool_only_critical_addons` | `azure-infrastructure` | same | intentionally changed | Default `false` → `true`. Set `false` for the migration so the system pool isn't tainted and rotated during cutover. |
| `default_node_pool_vm_size` | `azure-infrastructure` | same | ported |  |
| `enable_keda` | `azure-platform` | same | ported |  |
| `enable_managed_redis` | `azure-infrastructure` | same | ported |  |
| `helm_release_timeout` | `azure-platform` | same | ported |  |
| `kubernetes_version` | `azure-infrastructure` | same | ported |  |
| `location` | `azure-infrastructure` | same | ported |  |
| `managed_redis_high_availability_enabled` | `azure-infrastructure` | same | ported |  |
| `managed_redis_sku_name` | `azure-infrastructure` | same | ported |  |
| `name` | `azure-infrastructure` | same | ported |  |
| `postgres_high_availability_mode` | `azure-infrastructure` | same | ported |  |
| `postgres_pgbouncer_enabled` | `azure-infrastructure` | same | ported |  |
| `postgres_sku_name` | `azure-infrastructure` | same | ported |  |
| `postgres_storage_mb` | `azure-infrastructure` | same | ported |  |
| `postgres_storage_tier` | `azure-infrastructure` | same | ported |  |
| `private_dns_zone_name` | `azure-infrastructure` | same | ported |  |
| `reducto_api_subdomain` | `azure-infrastructure` | same | ported |  |
| `reducto_extra_values_files` | `azure-platform` | same | ported |  |
| `reducto_helm_chart` | `azure-platform` | `reducto_helm_chart_oci` | renamed | Same default. Translate the name in tfvars. |
| `reducto_helm_chart_version` | `azure-platform` | same | intentionally changed | Default `1.12.6` → `null` (use `CHART_VERSION`). The migration helper pins the chart the legacy release runs; upgrade it later as its own plan. |
| `reducto_helm_repo_password` | `azure-platform` | same | ported |  |
| `reducto_helm_repo_username` | `azure-platform` | same | ported |  |
| `reducto_node_pool_vm_size` | `azure-infrastructure` | same | ported |  |
| `resource_group_name` | `azure-infrastructure` | same | ported |  |
| `subscription_id` | `azure-infrastructure` | same | ported |  |

### Azure outputs

| Legacy | New root | New name | Status | Migration action / notes |
| --- | --- | --- | --- | --- |
| `managed_redis_hostname` | `azure-infrastructure` | none | dropped | Added by reducto-onprem-azure#7 the same day, so no customer reads it yet. The value is inside `platform_secrets.redis_url`. |
| `managed_redis_port` | `azure-infrastructure` | none | dropped | Added by reducto-onprem-azure#7 the same day, so no customer reads it yet. The value is inside `platform_secrets.redis_url`. |
| `postgres_administrator_login` | `azure-infrastructure` | `platform_config.postgres_administrator_login` | renamed | Now a key of `platform_config`. |
| `postgres_administrator_password` | `azure-infrastructure` | none | dropped | The password is only inside `platform_secrets.database_url`. Before migrating, check that nothing reads this output. |
| `postgres_fqdn` | `azure-infrastructure` | `platform_config.postgres_fqdn` | renamed | Now a key of `platform_config`. |
| `postgres_private_dns_zone_name` | `azure-infrastructure` | none | dropped | The zone still exists (`azurerm_private_dns_zone.postgres`) but isn't output. `platform_config.private_dns_zone_name` is the Reducto zone, not this one. Before migrating, check that nothing reads this output. |
| `reducto_private_link_service_alias` | `azure-platform` | same | ported |  |
| `storage_primary_access_key` | `azure-infrastructure` | `platform_secrets.storage_primary_access_key` | renamed | Now a key of `platform_secrets`. |
| `storage_primary_connection_string` | `azure-infrastructure` | `platform_secrets.storage_connection_string` | renamed | Now a key of `platform_secrets`. |

### Azure resources

| Legacy | New root | New name | Status | Migration action / notes |
| --- | --- | --- | --- | --- |
| `azurerm_cognitive_account.reducto` | `azure-infrastructure` | same | ported |  |
| `azurerm_kubernetes_cluster.main` | `azure-infrastructure` | same | ported |  |
| `azurerm_kubernetes_cluster_node_pool.reducto` | `azure-infrastructure` | same | ported |  |
| `azurerm_managed_redis.reducto` | `azure-infrastructure` | same | ported |  |
| `azurerm_postgresql_flexible_server.main` | `azure-infrastructure` | same | ported |  |
| `azurerm_postgresql_flexible_server_configuration.pgbouncer_enabled` | `azure-infrastructure` | `azurerm_postgresql_flexible_server_configuration.pgbouncer[0]` | renamed | `state mv` when PgBouncer is enabled. |
| `azurerm_postgresql_flexible_server_database.reducto` | `azure-infrastructure` | same | ported |  |
| `azurerm_private_dns_zone.onprem` | `azure-infrastructure` | `azurerm_private_dns_zone.reducto` | renamed | `state mv`. Zone name is unchanged. |
| `azurerm_private_dns_zone.postgres` | `azure-infrastructure` | same | ported |  |
| `azurerm_private_dns_zone.redis` | `azure-infrastructure` | same | ported |  |
| `azurerm_private_dns_zone_virtual_network_link.onprem` | `azure-infrastructure` | `azurerm_private_dns_zone_virtual_network_link.reducto` | renamed | `state mv`. |
| `azurerm_private_dns_zone_virtual_network_link.postgres` | `azure-infrastructure` | same | ported |  |
| `azurerm_private_dns_zone_virtual_network_link.redis` | `azure-infrastructure` | same | ported |  |
| `azurerm_private_endpoint.redis` | `azure-infrastructure` | same | ported |  |
| `azurerm_private_link_service.reducto` | `azure-platform` | `azurerm_private_link_service.reducto[0]` | renamed | Cross-state `state mv` into the platform state when Private Link is enabled. |
| `azurerm_resource_group.main` | `azure-infrastructure` | same | ported |  |
| `azurerm_role_assignment.aks_network_contributor` | `azure-infrastructure` | same | ported |  |
| `azurerm_role_assignment.web_app_routing_dns_contributor` | `azure-infrastructure` | same | ported |  |
| `azurerm_storage_account.main` | `azure-infrastructure` | same | ported |  |
| `azurerm_storage_container.reducto` | `azure-infrastructure` | same | ported |  |
| `azurerm_subnet.aks` | `azure-infrastructure` | same | ported |  |
| `azurerm_subnet.postgres` | `azure-infrastructure` | same | ported |  |
| `azurerm_subnet.redis` | `azure-infrastructure` | same | ported |  |
| `azurerm_subnet.storage` | `azure-infrastructure` | same | ported |  |
| `azurerm_virtual_network.main` | `azure-infrastructure` | same | ported |  |
| `helm_release.reducto` | `azure-platform` | `module.reducto.helm_release.reducto` | renamed | Cross-state `state mv` into the platform state. |
| `kubectl_manifest.nginx-ingress-controller` | `azure-platform` | `kubectl_manifest.nginx_ingress_controller` | renamed | Cross-state `state mv` into the platform state (runbook: Partition the offline Azure state). |
| `random_password.administrator_password` | `azure-infrastructure` | `random_password.administrator` | renamed | `state mv`. Set `postgres_password_length = 16` so the password isn't rotated. |
| `random_pet.name_prefix` | `azure-infrastructure` | same | ported |  |

### Azure modules

| Legacy | New root | New name | Status | Migration action / notes |
| --- | --- | --- | --- | --- |
| `subnet_addrs` | `azure-infrastructure` | same | ported |  |

### Azure new inputs to set for the migration

The first migration plan needs these values. Most are new inputs; the rest need a value other than their default.

| Input | Root | Value for the migration |
| --- | --- | --- |
| `postgres_password_length` | `azure-infrastructure` | `16`, so the administrator password isn't rotated. |
| `default_node_pool_only_critical_addons` | `azure-infrastructure` | `false`, so the system pool isn't tainted and rotated during cutover. |
| `aks_builtin_keda_enabled` | `azure-infrastructure` | `false` for the migration, and keep it `false` afterwards: AKS keeps reporting the disabled profile, so removing it plans a change on every run (runbook: KEDA settle gate). |
| `keda_take_ownership` | `azure-platform` | `true` for the first platform apply only, then back to `false`. |
| `internal_load_balancer_frontend_id` | `azure-platform` | The frontend ID the adopted Private Link Service already uses. |
| `enable_prometheus` | `azure-platform` | `false` for the first plan unless it is part of the cutover. |
| `infrastructure`, `infrastructure_secrets` | `azure-platform` | Required. Generated by the wrapper from the infrastructure outputs; don't copy them into tfvars. |
