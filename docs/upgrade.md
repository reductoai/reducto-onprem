# Upgrade

Bump the chart version, re-apply. Specifics per release go under their own heading.

## General procedure

The default chart version is pinned in `helm/reducto-values/CHART_VERSION` and is the version CI renders `helm/reducto-values/values.yaml` against on every PR. The TF variable `reducto_helm_chart_version` defaults to `null`, meaning "use the pinned version." Override the TF variable to pilot a newer chart without committing the pin change, or bump `CHART_VERSION` (and commit) to move the default for everyone.

1. Bump `helm/reducto-values/CHART_VERSION` to the new version.
2. Review the release notes for the target version below. Watch for:
   - Breaking changes to values schema
   - New required variables
   - New default-enabled Deployments, StatefulSets, DaemonSets, Services,
     autoscalers, RBAC, persistent volumes, and image repositories
   - Database migrations (run automatically by the chart; allow extra time on apply)
3. Render the old and new chart pins with every cloud overlay and compare their
   complete Kubernetes object and container-image inventories. A successful
   render does not by itself prove that newly defaulted workloads are supported.
4. Review capacity, scheduling, storage, network, IAM/RBAC, autoscaling,
   observability, air-gap mirroring, and rollback requirements for each new
   workload. Keep application deployment configuration in the chart; add cloud
   infrastructure or overlay values here only where the workload needs them.
5. Run `terraform plan` and review the diff.
6. Run `terraform apply`.
7. Verify `/health` and the readiness and dependency health of every newly
   introduced workload.

If something goes wrong mid-upgrade, roll back by pinning the prior version (either in `CHART_VERSION` or the TF var) and re-applying. Helm keeps the previous revision; Terraform's `helm_release` triggers a rollback when the version drops.

## Release notes

Release notes are appended here as part of the release-please PR for each version. The canonical list is [CHANGELOG.md](https://github.com/reductoai/reducto-onprem/blob/main/CHANGELOG.md); this file carries longer-form upgrade guidance for any release that needs it.

### ClickHouse storage class

The cloud overlays now set the ClickHouse storage class. If your ClickHouse
PVCs are stuck in `Pending`, delete them before you apply:

```bash
kubectl -n reducto delete pvc reducto-clickstack-clickhouse-data reducto-clickstack-clickhouse-logs
```

### Installer pin: 1.12.18 → 1.12.25

The repository values pass the chart-key drift check and render for every
overlay against the published `1.12.25` chart. Compared with `1.12.18`, the
rendered objects change in these ways:

- The application image tag moves to `v1.12.25`, and `gpuOcrImage.tag` moves
  to `v1.12.25-cg-gpu`.
- Chart pods that do not call the Kubernetes API set
  `automountServiceAccountToken: false`.
- The ClickStack pods now set resource requests and limits: the app requests
  `1Gi` memory and `50m` CPU, and ClickHouse requests `6Gi` memory and `500m`
  CPU. The post-deploy Job requests `512Mi`. Check that the observability
  node pool has room for ClickHouse's `6Gi` request before upgrading.
- The bundled Replicated SDK moves from `1.5.1` to `1.19.12`.
- The HTTP container port is named `http`, and the ClickStack Service sets
  `trafficDistribution: PreferSameZone`.
- On a fresh install with no `clickstack.hyperdx.seedUser.email`, the HyperDX
  admin is seeded as `admin@example.com` instead of `admin@reducto.ai`. An
  existing install keeps its seeded admin.

**The io worker is gone.** From `1.12.25` the cpu worker runs every endpoint,
and the chart fails the render if an enabled `streaqWorkers` entry has
`workerName: io` or if `env.STREAQ_IO_WORKER_ENABLED` is set. Before you
upgrade a new Reducto architecture install:

- Delete the `streaqWorkers.io` entry from your values files. With
  `--reuse-values`, set `streaqWorkers.io.enabled: false` instead.
- Remove `env.STREAQ_IO_WORKER_ENABLED` and `env.IO_WORKER_CONCURRENCY`. The
  chart sets `STREAQ_IO_WORKER_ENABLED=false` itself for older images.
  `--reuse-values` keeps a saved `env.STREAQ_IO_WORKER_ENABLED`, and
  `--set env.STREAQ_IO_WORKER_ENABLED=null` doesn't clear it, so the render
  still fails. Save the release's values with
  `helm get values reducto -n reducto -o yaml > values-current.yaml`, delete
  both keys from that file, and upgrade with `-f values-current.yaml` instead
  of `--reuse-values`. Terraform doesn't reuse values, so removing the keys
  from your values files is enough there.

The `new-architecture-smoke.yaml` overlay and the agent-service examples in
the install guides no longer enable the io worker. The upgrade removes the
`reducto-streaq-io` Deployment and its PodDisruptionBudget.

The Redis-CA mounts, `REDIS_CA_CERT_PATH`, and the CA checksum annotation
render identically to `1.12.18` for the GCP, Azure, and new-architecture
overlays. A deployment with managed Redis sees no new Redis cutover from this
pin change. New Reducto architecture workloads stay disabled by default.

The per-version Redis-CA allow-list is now a minimum chart version
(`redis_ca_min_chart_version`, default `1.12.3`). The chart's values schema has
rejected unknown keys since `1.12.18`, so a later chart that dropped
`redis.tls.*` fails the render instead of silently skipping the mount. Callers
of `terraform/shared/reducto-release` that set
`redis_ca_supported_chart_versions` must switch to `redis_ca_min_chart_version`.

On GCP with `enable_managed_redis = true` and `mount_managed_redis_ca` unset,
a `reducto_helm_chart_version` override that wasn't on the old allow-list (for
example `1.12.24`) now counts as supported. The next apply then connects
Reducto to Memorystore even if you haven't changed the chart version. To keep
the instance unused, set `mount_managed_redis_ca = false` before you upgrade.

For application changes in `1.12.19` through `1.12.25`, including CVE patches,
see the [on-prem changelog](https://docs.reducto.ai/onprem/changelog).

### Installer pin: 1.12.4 → 1.12.18

Rendering every cloud overlay against `1.12.4` and `1.12.18` gives the same
Kubernetes objects; only the application image tag changes. Streaq stays
disabled by default, and the Redis-CA mounts render identically, so `1.12.18`
is on the Redis-CA allow-list. Chart `1.12.18` validates values against a JSON
schema, which needed these values changes:

- `resources.requests.cpu` must be a string (`"8"`, not `8`). Customer
  overrides with numeric CPU requests fail `helm upgrade` until quoted.
- `setTrafficDistribution` must be a boolean. It is now `true`, which lets the
  chart choose `PreferSameZone` on Kubernetes 1.34+ and `PreferClose` on
  1.30-1.33 (including AKS 1.33).

GPU OCR: the chart's default `gpuOcrImage.tag` (`{version}-gpu`) is never
published. The only GPU image is the Chainguard build, `v{version}-cg-gpu`,
which runs as non-root on port 8888. The values now pin
`gpuOcrImage.tag: "v1.12.18-cg-gpu"`, set `gpuOcr.port: 8888`, and enable the
`/ready` startup and readiness probes so a pod is only Ready once its OCR models
are loaded on the GPU. Bump the tag together with `CHART_VERSION`.

### Consolidated installer pin: 1.12.4

The consolidated installer now pins Reducto chart `1.12.4`, replacing its
original GCP-derived `1.10.8` pin and the legacy AWS `1.11.32` default. The
repository values passed the chart-key drift check and rendered for AWS, GCP,
and Azure against the authenticated `1.12.4` OCI chart. The live migration
rehearsal below remains the prior `1.12.2` certification and must be repeated
for `1.12.4` before calling the new pin production-certified.

Chart 1.12.x adds optional in-cluster inference, LibreOffice, Redis, shared
model-cache/scratch storage, HTTP canary, and expanded security/DNS controls.
Those features remain disabled unless explicitly configured. The consolidated
values set `dnsConfigNoAAAA: false` so dual-stack customer clusters retain AAAA
resolution instead of inheriting the chart's IPv4 optimization.

Chart `1.12.4` also contains the new Reducto architecture. Its defaults have
`streaqWorkerDefaults.enabled: false`, `streaqWorkers: {}`, and
`redis.enabled: false`. The consolidated values intentionally do not override
those defaults.
Rendering the AWS, GCP, and Azure overlays produces no new Reducto architecture
worker, UI, autoscaler, or Redis workload. Chart keys and application
environment variables retain their upstream names; use those exact names in
configuration.

**GCP managed Redis needs a specific check before upgrading.** Chart `1.12.4` is
the first pin added to the Redis-CA render allow-list
(`chart_versions_with_redis_ca` in `terraform/gcp/addons.tf` and
`redis_ca_supported_chart_versions` in `terraform/shared/reducto-release`).
Moving the default pin to `1.12.4` therefore flips `mount_managed_redis_ca` on
by default for any deployment with `enable_managed_redis = true`: Terraform
starts passing `REDIS_URL`, creates the `reducto-redis-ca` Secret, and the
Reducto release rolls onto Memorystore — an in-application cutover, not just a
chart bump. Deployments that provisioned managed Redis under the prior `1.12.2`
pin had it Terraform-owned but unconsumed and will see this activate for the
first time on the next apply. Review this before upgrading; set
`mount_managed_redis_ca = false` explicitly if the cutover to the new Reducto
architecture or another Redis-backed feature is not intended yet. See the
managed Redis section of [docs/install/gcp.md](install/gcp.md) for details.

### Planned chart 1.13 compatibility boundary

Chart `1.13` has not been created or pinned in this repository. It is expected
to enable the new Reducto architecture by default and introduce additional
microservices. Those workloads are not part of the current `1.12.25` installer
pin or legacy-state migration. New installations remain on `1.12.25`
until the pin is deliberately changed.

When `1.13` is available, treat the pin change as a compatibility project:

- compare rendered object and image inventories for every cloud;
- verify resource requests, node placement, disruption budgets, KEDA behavior,
  Redis and other service dependencies, storage, RBAC, and network access;
- update air-gap image manifests and operational monitoring;
- smoke-test a new install and an upgrade from the current `1.12.25` baseline;
  and
- publish the chart compatibility change in the installer release notes.

The Helm chart should remain the owner of these microservice Deployments and
their application configuration. Terraform should provide cloud primitives and
pass only cloud-specific integration values rather than duplicating workload
definitions.

Before publishing a release, run the CI `helm-render` job and review the
customer release notes supplied by Reducto.

### Legacy notes (ported from `reducto-onprem-infra/MIGRATION_GUIDE.md`)

These predate this repo but are still relevant for customers migrating from the legacy `reducto-onprem-infra` installer.

#### 1.8.0 → 1.9.0

- EKS control plane upgraded from Kubernetes 1.34 → 1.35. EKS performs a rolling upgrade of the control plane; add-ons update after the control plane completes. Minimal downtime expected.
- EKS add-ons bumped: `kube-proxy` v1.34.1 → v1.35.0, `vpc-cni` v1.21.1-eksbuild.1 → .3, `aws-ebs-csi-driver` v1.54.0 → v1.55.0. CoreDNS + Pod Identity Agent remain unchanged.
- System + GPU node AMI release version bumped from `1.34.2-20260120` to `1.35.0-20260129`.
- Prometheus and Alertmanager now ship with `priorityClassName: system-cluster-critical`.
- No manual steps required.

#### 1.7.0 → 1.8.0

- RDS Terraform module: 6.10.0 → 7.1.0 (major).
- PostgreSQL engine: 16.6 → 17.7 (major). Requires `allow_major_version_upgrade = true` on the RDS resource for the upgrade to proceed.
- Migrated from `password` to `password_wo` (write-only attribute; requires Terraform 1.11+).
- Passwords are no longer stored in Terraform state.
- Before applying, run `terraform plan` and review the database block carefully — major engine upgrades can take 20+ minutes and block writes during the switchover.
