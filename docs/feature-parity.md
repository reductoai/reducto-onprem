# Cloud feature parity

Feature parity means that every supported cloud provides the same Reducto
operating capabilities. It does not mean that the underlying managed services
or Terraform inputs must be identical: EKS, GKE, and AKS deliberately use their
cloud-native networking, identity, database, and autoscaling primitives.

## Current capability matrix

| Capability | AWS | GCP | Azure |
| --- | --- | --- | --- |
| Managed Kubernetes | EKS | GKE | AKS |
| Managed PostgreSQL | RDS + RDS Proxy | Cloud SQL | Flexible Server + PgBouncer |
| Object storage | S3 | GCS | Blob Storage |
| Managed Redis-compatible service | ElastiCache for Valkey (opt-in) | Memorystore for Redis (opt-in) | Azure Managed Redis (opt-in) |
| Private worker nodes/networking | Yes | Yes | Yes |
| Reducto release through the shared module | Yes | Yes | Yes |
| KEDA worker autoscaling | Helm chart | Helm chart | Helm chart |
| Ingress | ingress-nginx | GKE managed internal ingress by default; ingress-nginx opt-in | AKS application routing |
| TLS automation | Optional cert-manager DNS01 | Optional cert-manager DNS01 | Private ingress/DNS; certificate policy is deployment-specific |
| Prometheus stack | Enabled by default; opt-out | Enabled by default; opt-out | Enabled by default; opt-out |
| Queue-depth database metrics and alerts | Telegraf + PrometheusRule | Telegraf + PrometheusRule | Not yet implemented |
| Datadog | Optional | Optional | Optional |
| OpenTelemetry collector | Optional | Optional | Not yet implemented |
| GPU node pool + NVIDIA plugin | Optional | Optional | Not yet implemented |
| vLLM | Optional | Optional | Not yet implemented |
| Private endpoint for the Reducto API | Cloud load-balancer controls | Cloud load-balancer controls | Private Link Service |

## Intentional differences

- Node autoscaling remains cloud-native: Karpenter on AWS and managed cluster
  autoscaling on GCP/AKS.
- AWS uses RDS Proxy, GCP connects directly to private Cloud SQL, and Azure can
  use Flexible Server's built-in PgBouncer.
- Azure's existing deployment model is private by default and uses AKS
  application routing plus Private Link. It therefore does not require the
  Cloudflare DNS01 workflow used by the AWS and GCP public-hostname path.
- AWS, GCP, and Azure do not authorize `0.0.0.0/0` for their Kubernetes API
  endpoints by default. Public bootstrap access must be explicitly enabled or
  supplied as a restricted CIDR.
- Machine types, accelerator names, identity bindings, storage credentials,
  and deletion-protection mechanics should remain provider-specific inputs.

## Interface differences to evaluate

These are analysis items, not commitments to force identical Terraform APIs:

1. AWS and GCP enable Prometheus, KEDA, and Telegraf by default, while AWS
   uses ingress-nginx and GCP defaults to GKE-managed ingress with community
   ingress-nginx available as an opt-in. Azure enables the Prometheus stack
   alongside its AKS-managed ingress and platform KEDA. All three clouds make cert-manager an
   explicit opt-in because it requires customer Cloudflare credentials.
2. AWS exposes `enable_reducto`; GCP currently always installs Reducto. A common
   switch would help infrastructure-only staging and teardown workflows.
3. GPU sizing is more configurable on GCP. AWS currently exposes a boolean for
   its fixed managed GPU node group. This is acceptable until customers need
   instance-family or accelerator selection.
4. Azure still needs optional OTel, GPU/NVIDIA, vLLM, and queue-alert support to
   reach full operating parity. Those should be added based on deployment need,
   without delaying the baseline AKS/Postgres/Blob/Private Link migration.
5. All clouds use the maintained `alekc/kubectl` provider. Legacy AWS state
   must replace the former `gavinbunney/kubectl` provider identity before its
   resource-address moves; the migration runbook includes that step.

Any future normalization should be introduced with backward-compatible
defaults and an explicit state/plan review in the migration guide.
