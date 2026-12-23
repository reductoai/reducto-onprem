# Customizing the Reducto release

The Helm chart + `helm/reducto-values/values.yaml` **is** the product. The Terraform in this repo is convenience scaffolding that provisions known-compatible infrastructure (cluster + DB + bucket + cloud LB) and then installs the chart. If you'd rather bring your own cluster, use the chart directly.

## The values file

`helm/reducto-values/values.yaml` holds the opinionated defaults we guarantee work with the current chart version. Edit it in your fork to customize the deployment — same model as every other Helm chart you've installed.

For a complete list of knobs the upstream chart exposes, run:

```sh
make helm-show-values
# or:
helm show values oci://registry.reducto.ai/reducto-api/reducto \
    --version "$(cat helm/reducto-values/CHART_VERSION)"
```

Our `values.yaml` is intentionally a curated subset. Anything the chart supports but isn't in our file will still apply — just add it under the right key in your fork.

CI renders this file against the chart version pinned in `helm/reducto-values/CHART_VERSION` on every PR. Any key you add that the chart doesn't recognize fails the `values-schema drift check` — safer than the usual Helm behavior of silently ignoring unknown keys.

## What Terraform overrides

When you install via `terraform/gcp` or `terraform/aws`, the module layers values in this order (last wins):

```
helm/reducto-values/values.yaml          (you edit this)
helm/reducto-values/<aws|gcp>.yaml       (internal cloud overlay — upstream-maintained)
TF-computed                              (ingress.host, env vars, cloud creds)
```

Fields TF owns — don't bother setting these in your fork, they always get overridden:

| Field | Source |
| --- | --- |
| `ingress.host` | `var.reducto_host` |
| `env.DATABASE_URL` | TF-provisioned Postgres connection string |
| `env.BUCKET` | TF-provisioned GCS / S3 bucket |
| `env.SKIP_AUTH` | `var.disable_auth` |
| `env.GCP_PROJECT_ID` / `GCP_API_KEY` / `GCP_ACCESS_KEY_ID` / etc. | GCP project + HMAC key + SA key TF creates |
| `serviceAccount.annotations.eks.amazonaws.com/role-arn` | AWS IRSA role TF creates |

Everything else is yours to tune.

## Bring-your-own-cluster (pure Helm, no Terraform)

If you already run a Kubernetes cluster and want to bring your own Postgres + object storage, skip the Terraform entirely:

```sh
helm install reducto oci://registry.reducto.ai/reducto-api/reducto \
  --version "$(cat helm/reducto-values/CHART_VERSION)" \
  --namespace reducto --create-namespace \
  -f helm/reducto-values/values.yaml \
  --set ingress.host=reducto.yourdomain.com \
  --set env.DATABASE_URL='postgresql://...' \
  --set env.BUCKET='your-bucket-name'
```

See [docs/install/byo-cluster.md](../install/byo-cluster.md) for cluster prerequisites and the full list of inputs.

## Forking workflow

1. Fork `github.com/reductoai/reducto-onprem`.
2. Rebase periodically on upstream (`git pull upstream main`). When we bump default values upstream, Git conflicts surface the specific lines that changed — resolve them like any other merge. This is the normal cost of customizing any Helm chart; most fleets accept it.
3. The repo's `helm/reducto-values/CHART_VERSION` is the version CI renders against. Bump it deliberately after verifying the new chart against your overrides.

## Examples

### Tighten worker scaling

```yaml
worker:
  scaling:
    minReplicaCount: 10
    maxReplicaCount: 200
```

### Attach your service-mesh sidecar

```yaml
http:
  podAnnotations:
    linkerd.io/inject: enabled

worker:
  podAnnotations:
    linkerd.io/inject: enabled
```

### Switch to GKE Workload Identity instead of SA-key auth

```yaml
serviceAccount:
  annotations:
    iam.gke.io/gcp-service-account: reducto@your-project.iam.gserviceaccount.com
```

(Pair this with a `google_service_account_iam_member` grant. Open an issue if you need this as a first-class Terraform variable.)

### Use your existing ingress controller

If you're bringing your own ingress, change the class in `values.yaml` and turn off our installer:

```yaml
ingress:
  className: "your-ingress-class"
  annotations:
    your-ingress-controller.example.com/custom: "..."
```

Set `enable_ingress_nginx = false` in your Terraform tfvars so we don't deploy a
second controller. This is already the GCP default; it also selects GKE's
managed internal ingress path rather than installing community ingress-nginx.

## Addon values

Addon values (cert-manager, ingress-nginx, prometheus, otel, keda, etc.) live under `helm/addon-values/<addon>/{base,aws,gcp}.yaml`. There's no per-addon single-values pattern today — if you need to customize an addon, either edit the appropriate overlay directly or turn the addon off (`enable_cert_manager = false`, etc.) and bring your own. Most customers don't need to touch these.
