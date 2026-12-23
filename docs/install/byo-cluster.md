# Install on your own Kubernetes cluster

If you already run a Kubernetes cluster — managed (EKS, GKE, AKS), self-hosted (kubeadm, k3s, Talos), bare metal, or anywhere else — you can install Reducto directly via Helm. The Terraform roots in this repo are scaffolding for customers who want turnkey cluster + DB + bucket provisioning. The chart doesn't need any of that.

## Cluster prerequisites

| Requirement | Why | Default satisfied by |
| --- | --- | --- |
| Kubernetes 1.28+ | Chart template features | GKE/EKS/AKS managed, recent k3s/kubeadm |
| An ingress controller | Chart emits a `Networking.k8s.io/v1 Ingress` | ingress-nginx, Traefik, contour, HAProxy, etc. |
| A `StorageClass` (if using Prometheus) | Prometheus + Alertmanager PVCs | default on most managed clusters |
| CNI + CSI | Pod networking + PVs | default on managed clusters; install separately on bare metal |
| Workload identity *or* service account with object-storage access | Reducto workers read/write the bucket | GKE Workload Identity, EKS IRSA, or a mounted SA key for on-prem |

**Not required**: cert-manager, Prometheus, KEDA, Datadog. Install those separately if you want them; the chart runs without.

## External dependencies you provide

### Postgres

- Version: 15+ (16 and 17 tested)
- Connectivity: reachable from the cluster's pod network
- DB role: a user with CREATE / INSERT / UPDATE / DELETE on the `reducto` database
- Connection string: `postgresql://user:pass@host:5432/reducto?sslmode=require`

Managed options: Cloud SQL (GCP), RDS (AWS), Azure Database for PostgreSQL, Crunchy Data, Neon, self-hosted via the Zalando operator or CloudNative-PG — all fine. The chart talks to Postgres over a standard connection URL; it doesn't care where it lives.

### Object storage

Reducto stores documents and intermediate artifacts in object storage. Two compatible modes:

1. **Native cloud SDK** — set `env.GCP_PROJECT_ID` / `env.GCP_ACCESS_KEY_ID` / etc. for GCS, or rely on IAM (IRSA/Workload Identity) for S3.
2. **S3-compatible HMAC** — works with MinIO, Ceph, Wasabi, Backblaze B2, SeaweedFS, etc. Set `env.S3_ENDPOINT_URL` + `env.S3_ACCESS_KEY_ID` + `env.S3_SECRET_ACCESS_KEY` + `env.BUCKET`.

Lifecycle: Reducto's stock config deletes objects after 24 hours. If you store them longer, manage that with your own lifecycle policy.

## Install

```sh
git clone https://github.com/reductoai/reducto-onprem.git
cd reducto-onprem

# Log in to the Reducto OCI registry (creds come from Reducto or Replicated license).
helm registry login registry.reducto.ai \
  --username <your-username> \
  --password <your-password>

# Install. --set values take precedence over the file.
helm install reducto oci://registry.reducto.ai/reducto-api/reducto \
  --version "$(cat helm/reducto-values/CHART_VERSION)" \
  --namespace reducto --create-namespace \
  -f helm/reducto-values/values.yaml \
  --set ingress.host=reducto.yourdomain.com \
  --set env.DATABASE_URL='postgresql://reducto:SECRET@db.internal:5432/reducto?sslmode=require' \
  --set env.BUCKET='reducto-prod-storage' \
  --set env.GCP_ACCESS_KEY_ID='GOOG1...' \
  --set env.GCP_SECRET_ACCESS_KEY='...'
```

Move `--set` values into a local `overrides.yaml` (gitignored) if you don't want them in shell history:

```yaml
# overrides.yaml (in your fork, gitignored or encrypted)
ingress:
  host: reducto.yourdomain.com
env:
  DATABASE_URL: postgresql://reducto:SECRET@db.internal:5432/reducto?sslmode=require
  BUCKET: reducto-prod-storage
  GCP_ACCESS_KEY_ID: GOOG1...
  GCP_SECRET_ACCESS_KEY: ...
```

Then:

```sh
helm install reducto oci://registry.reducto.ai/reducto-api/reducto \
  --version "$(cat helm/reducto-values/CHART_VERSION)" \
  --namespace reducto --create-namespace \
  -f helm/reducto-values/values.yaml \
  -f overrides.yaml
```

## Addons (optional)

The chart works standalone. If you want the addons our TF roots install (cert-manager, ingress-nginx, KEDA, Prometheus, Datadog, OpenTelemetry), install them separately via their own Helm charts using the values files we already maintain:

```sh
# Example: deploy ingress-nginx with the same tuning our TF roots use
helm install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx --create-namespace \
  -f helm/addon-values/ingress-nginx/base.yaml
```

Cloud-specific overlays (`helm/addon-values/<addon>/{aws,gcp}.yaml`) are there if you want to copy the annotations we apply to managed-cloud LBs.

## Verify

```sh
kubectl -n reducto get pods
# reducto-reducto-http       2/2 Running
# reducto-reducto-worker     5/5 Running
# replicated                 1/1 Running

kubectl port-forward -n reducto svc/reducto-reducto-http 8080:80
curl -sf http://localhost:8080/health   # → "OK"
```

Hit `/parse` with your auth setup — see [docs/operations/auth.md](../operations/auth.md) for the three auth configurations.

## What you give up vs the TF path

- **No provisioning** — you manage cluster + DB + bucket lifecycle yourself.
- **No pinned tested combo** — the TF roots install against known-good versions of every addon. Your cluster, your version combinations.
- **No Terraform state for the deploy** — changes happen via `helm upgrade`, not `terraform apply`.

Everything else is the same: same chart, same image pulls, same runtime behavior.
