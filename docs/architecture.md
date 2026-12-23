# Architecture

The turnkey installers provision managed Kubernetes, PostgreSQL, object
storage, networking, and supporting services in the customer's cloud account.
All three roots deploy the same Reducto chart through shared Terraform modules
and cloud-specific values overlays.

## Components

| Component | AWS | GCP | Azure |
| --- | --- | --- | --- |
| Kubernetes | EKS | Private-node GKE | AKS |
| PostgreSQL | RDS PostgreSQL + RDS Proxy | Private Cloud SQL | Private Flexible Server + PgBouncer |
| Object storage | S3 | GCS | Blob Storage |
| Managed Redis-compatible service | ElastiCache for Valkey | Memorystore for Redis | Azure Managed Redis |
| Workload credentials | IAM role/IRSA annotation | Service account key + HMAC | Storage and Vision credentials |
| Ingress | ingress-nginx | GKE managed internal ingress by default; ingress-nginx opt-in | AKS application-routing nginx |
| DNS/TLS | Optional cert-manager DNS01 | Optional cert-manager DNS01 | Private DNS; customer private PKI or upstream TLS |
| Worker autoscaling | KEDA + Karpenter | KEDA + GKE autoscaler | KEDA + AKS autoscaler |
| Observability | Prometheus by default, optional Datadog/OTel | Prometheus by default, optional Datadog/OTel | Prometheus by default, optional Datadog |
| Private API connectivity | Cloud load-balancer controls | Cloud load-balancer controls | Internal load balancer + Private Link |

Provider-native services intentionally differ. See [cloud feature
parity](feature-parity.md) for the operating-capability comparison and remaining
follow-ups.

## Reducto diagrams

The provider-specific Eraser source files for the Reducto target topology are
documented in [Reducto architecture diagrams](architecture-diagrams.md).
They preserve the provider-native infrastructure while replacing the active
legacy worker path with Reducto workers plus managed Redis.

## Repository layout

```text
terraform/
  aws/                 # EKS + RDS + S3 customer root
  gcp/                 # GKE + Cloud SQL + GCS customer root
  azure-infrastructure/ # AKS + Flexible Server + Blob customer root
  azure-platform/       # Kubernetes and Helm resources after AKS exists
  shared/              # Reducto, KEDA, and Datadog modules
helm/
  reducto-values/      # customer values + AWS/GCP/Azure overlays
  addon-values/        # shared addon defaults + cloud overlays
examples/              # minimal and production compositions
```

AWS and GCP each use one `terraform/<cloud>` root. Azure applies the
infrastructure root before the platform root. Kubernetes
components that have identical lifecycle and inputs live under
`terraform/shared`; infrastructure remains provider-native in each cloud root.

## Values flow

```text
helm/reducto-values/values.yaml
                 +
helm/reducto-values/<cloud>.yaml
                 +
optional cert-manager overlay
                 +
Terraform-computed cloud values and credentials
                 +
ingress.host, DATABASE_URL, BUCKET, optional managed REDIS_URL, and optional SKIP_AUTH
                 =
final Reducto Helm values
```

The chart version is pinned once in `helm/reducto-values/CHART_VERSION`. Every
cloud reads that pin unless `reducto_helm_chart_version` is explicitly set.

## Security defaults

- Kubernetes application nodes and PostgreSQL are placed on private networks.
- Optional managed Redis services are private, authenticated, encrypted in
  transit, and replace the chart's bundled Redis only when explicitly enabled.
- Kubernetes API access is private or CIDR-restricted through each cloud root;
  broad public API access is not a default.
- Object containers/buckets reject anonymous access. Azure's authenticated
  public Storage endpoint can be replaced with firewall rules or a Private
  Endpoint after the Terraform operator/CI path is designed.
- AWS and GCP can automate certificates through cert-manager, but it is off by
  default. Azure disables chart TLS until a customer private certificate or
  upstream gateway is configured.
- Database and storage deletion protections are enabled or exposed as explicit
  production controls.
- Application authentication remains enabled unless `disable_auth` is
  deliberately set for a fully isolated deployment.
