# Reducto on-prem

> **Preview (`v0.x`):** This installer is currently in `v0.x` preview. Existing deployments on the legacy per-cloud installers should continue using them for production until `v1.0.0`, or follow the [migration guide](./docs/migrate-from-legacy.md) to evaluate migrating.

Helm chart + Terraform for deploying [Reducto](https://reducto.ai) into your own Kubernetes cluster. The chart — installable directly via `helm install` — is the product. The Terraform in this repo is scaffolding that provisions known-compatible infrastructure (cluster + Postgres + object storage + cloud LB) for customers who want turnkey.

**Install paths**

| Path | When to use | Guide |
| --- | --- | --- |
| **Terraform, AWS** | Turnkey EKS + RDS + S3 | [docs/install/aws.md](./docs/install/aws.md) |
| **Terraform, GCP** | Turnkey GKE + Cloud SQL + GCS | [docs/install/gcp.md](./docs/install/gcp.md) |
| **Terraform, Azure** | Turnkey two-stage AKS + Flexible Server + Blob Storage | [docs/install/azure.md](./docs/install/azure.md) |
| **Helm, bring your own cluster** | You already run K8s (managed, self-hosted, bare metal) and have Postgres + object storage | [docs/install/byo-cluster.md](./docs/install/byo-cluster.md) |

## Quick start

Each cloud has its own prerequisites and first-apply flow, so start with the guide for your target environment:

- **AWS (EKS):** [docs/install/aws.md](./docs/install/aws.md) — `terraform/aws`. The EKS API endpoint is private by default, so run Terraform from a host with VPC connectivity or follow the guide's [restricted-CIDR endpoint setup](./docs/install/aws.md#3-create-terraformtfvars) for an external runner.
- **GCP (GKE):** [docs/install/gcp.md](./docs/install/gcp.md) — `terraform/gcp`. Fresh installs require a [staged first apply](./docs/install/gcp.md#4-apply) (apply a saved plan targeting `module.gke` first so the Kubernetes and Helm providers can reach the cluster, then plan and apply the platform).
- **Azure (AKS):** [docs/install/azure.md](./docs/install/azure.md) — two-stage split (`terraform/azure-infrastructure`, then `terraform/azure-platform`) wrapped by `scripts/azure-stack.sh`.
- **Bring your own Kubernetes cluster (Helm):** [docs/install/byo-cluster.md](./docs/install/byo-cluster.md) — install the OCI chart directly via `helm install`.

## What's in here

```
helm/
  reducto-values/
    values.yaml        # THE customer-editable defaults (read docs/operations/customizing.md)
    aws.yaml           # internal cloud overlay used by terraform/aws
    gcp.yaml           # internal cloud overlay used by terraform/gcp
    azure.yaml         # internal overlay used by terraform/azure-platform
  addon-values/        # values for cert-manager, ingress-nginx, prometheus, etc.
terraform/
  aws/                 # turnkey EKS + RDS + S3 root
  azure-infrastructure/ # Azure resource group, network, AKS, DB, storage, AI
  azure-platform/       # ingress, addons, Reducto, and Private Link on AKS
  gcp/                 # turnkey GKE + Cloud SQL + GCS root
  shared/              # portable modules (Reducto release, addons, agent sandbox) used from every root
docs/                  # MkDocs site
examples/              # tfvars fixtures for common sizings
```

The Reducto Helm chart itself is hosted externally at `oci://registry.reducto.ai/reducto-api/reducto`.

## Versioning

GitHub releases version this Terraform installer independently from the Reducto
application chart. For example, installer `v1.0.0` may pin chart `1.12.4`.
Installer tags provide immutable source references and include a signed archive,
checksum, certificate, and SBOM. See the [validation guidance](./docs/reference/validation.md)
for the fresh-install and migration gates that must pass before the first tag.

Chart `1.12.25` is the current compatibility baseline. Its optional new Reducto
architecture deployments are disabled by chart defaults. The future chart `1.13`
is expected to make the new Reducto architecture and additional microservices
default deployments; that workload change will be validated and pinned
separately after the chart is published.

## Contributing

- Install local tooling and hooks: `pip install -r requirements-dev.txt && pre-commit install`
- Run `make help` to see the available targets (lint, fmt, docs-serve, aws-*, gcp-*, azure-*, etc.)
- Commits must follow [Conventional Commits](https://www.conventionalcommits.org/) — changelog and releases are automated via release-please.

## License

See [LICENSE](./LICENSE).
