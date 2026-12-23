# Reducto on-prem

Deploy [Reducto](https://reducto.ai) into your own cloud account via Terraform + Helm.

This documentation covers:

- **[Architecture](architecture.md)** — what the installer provisions and how the pieces fit together.
- **[Install — GCP](install/gcp.md)** — primary, most-supported path (GKE).
- **[Install — AWS](install/aws.md)** — EKS, RDS Proxy, and S3.
- **[Install — Azure](install/azure.md)** — AKS with private ingress and Private Link.
- **[Operations](operations/observability.md)** — observability, GPU + vLLM, backups.
- **[Upgrade](upgrade.md)** — moving between chart versions.

The Reducto Helm chart itself is hosted at `oci://registry.reducto.ai/reducto-api/reducto`. This site and the underlying repository are the **installer/wrapper** — they wire up the cloud-specific pieces (networking, databases, object storage, IAM) and render per-cloud Helm values, so that a single `terraform apply` gets you a working deployment.

!!! note "Preview (`v0.x`)"
    This consolidated installer is in `v0.x` preview. Existing production deployments on the legacy per-cloud installers should remain there until `v1.0.0` or rehearse the [legacy migration runbook](migrate-from-legacy.md) first.

## Supported clouds

| Cloud | Status | Install guide |
| --- | --- | --- |
| Google Cloud (GKE) | Preview (`v0.x`) | [install/gcp.md](install/gcp.md) |
| AWS (EKS) | Preview (`v0.x`) | [install/aws.md](install/aws.md) |
| Azure (AKS) | Preview (`v0.x`) | [install/azure.md](install/azure.md) |

## Migrating from legacy installers

Existing deployments provisioned with the earlier per-cloud installers can migrate in place using the [legacy migration runbook](migrate-from-legacy.md) (preview during `v0.x`):

- [`reducto-onprem-infra`](https://github.com/reductoai/reducto-onprem-infra) — AWS legacy
- [`reducto-onprem-gcp`](https://github.com/reductoai/reducto-onprem-gcp) — GCP legacy
- [`reducto-onprem-azure`](https://github.com/reductoai/reducto-onprem-azure) — Azure legacy

Follow the migration runbook before changing your Terraform working directory. The legacy repositories remain the rollback source until migrations are rehearsed and accepted.
