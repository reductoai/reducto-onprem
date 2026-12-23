# Migrate from the legacy Terraform repositories

This runbook moves an existing AWS deployment from `reducto-onprem-infra`, a
GCP deployment from `reducto-onprem-gcp`, or an Azure deployment from
`reducto-onprem-azure` to this repository without recreating resources solely
because their Terraform addresses changed.

This is a state migration, not a new install. Test it against a copy of the
production state first. Run the production migration in a maintenance window,
with exclusive access to the state backend and the Kubernetes cluster.

Run the migration helper for your cloud, as described in the next section.
The rest of this page is the manual procedure: use it to understand what the
helper does.

## Migrate with the helper

`scripts/migrate/aws.sh`, `scripts/migrate/gcp.sh` and
`scripts/migrate/azure.sh` do the migration from checked-in code. Steps 1 to
4 below are for AWS and GCP. Azure splits one legacy state into two roots, so
it has its own steps under "Azure" at the end of this section.

For AWS and GCP, the address moves are `moved` and `removed` blocks in
`terraform/<cloud>/migrations.tf`; the helper does the rest: it backs up the
state, writes the inputs that keep the legacy shape, saves a plan, and checks
the plan before anything is applied.

Run `terraform/aws` or `terraform/gcp` itself as your Terraform root, from a
checkout of the release. Calling it as a module from another root adds a
`module.` prefix to every address, which `migrations.tf` doesn't cover.

### Before you run it

- Use Terraform 1.11 or newer for AWS and 1.7 or newer for GCP and Azure.
  The helper checks.
- Keep your legacy `terraform.tfvars` and any `TF_VAR_*` values. Pass the
  file to the helper as it is: you don't translate variable names. Terraform
  warns about legacy variables the new root no longer has; see the
  [legacy parity map](legacy-parity.md) for where each one went.
- If Datadog is on, the legacy tfvars must still set `datadog_api_key`, or
  the plan deletes the Datadog release and the check stops.
- Rehearse on a copy of the state in a disposable backend first. Run the
  real migration in a maintenance window, with automation that runs
  Terraform against this backend turned off.

### 1. Point the new root at the legacy state

Configure `terraform/<cloud>` with the legacy deployment's backend settings
(same bucket, key or prefix, and workspace), then initialize it:

```sh
terraform -chdir=terraform/aws init -reconfigure
terraform -chdir=terraform/aws state list
```

`state list` must show the legacy addresses. From here on, don't run the
legacy root against this state: both roots would own the same objects.

### 2. Dry run

```sh
scripts/migrate/aws.sh --legacy-tfvars /path/to/legacy/terraform.tfvars
```

The dry run changes nothing: it works on a copy of the root and of the state
in a mode-0700 work directory. It:

1. backs up the state into the work directory;
2. AWS only: swaps the legacy `gavinbunney/kubectl` provider for
   `alekc/kubectl` in the copy's state;
3. writes `migration.auto.tfvars` from the state: the add-ons you run, the
   running Kubernetes version (GCP), the EKS API access settings (AWS), the
   Memorystore settings and current database password (GCP), and the chart
   version your release runs. Your legacy tfvars win wherever both set a
   value;
4. AWS only: imports the `reducto` namespace the legacy Helm release created;
5. saves a plan and checks it with `scripts/migrate/assert_plan.py`.

The check fails on any delete or replace, on a create that isn't a
documented new feature, and on a plan that errored. It lists every move,
import, forgotten resource and update. Read each update: the ones a
migration is expected to make, and why, are in
[Expected updates](#expected-updates).

If the check fails, nothing has been applied. The usual causes:

- A delete for an add-on you run: an input is missing from the legacy
  tfvars, for example `datadog_api_key`.
- A delete for a resource you added to your copy of the legacy repository:
  `terraform/<cloud>` doesn't know it. Stop and contact Reducto; don't work
  around the check.

### 3. Apply

```sh
scripts/migrate/aws.sh --legacy-tfvars /path/to/legacy/terraform.tfvars --apply
```

`--apply` runs the dry run first and stops if its check fails. Then it
repeats the same steps on the real root and state and applies only the plan
that passed the check. Before each change to real state (the AWS provider
swap, and the apply) it prints the exact command and waits for you to type
`yes`; there's no flag to skip that.

It keeps a backup of the state from before the migration in
`~/.local/state/reducto-migrate` (or `$REDUCTO_MIGRATE_BACKUP_DIR`) and
prints the command that restores it. The backup holds secrets: delete it once
you've verified the migration. The restore puts the state back, but it
doesn't undo an apply.

If a run stops partway, run the same command again. It carries on from where
the earlier run stopped, and its restore command still points at the backup
from before the first run.

### 4. Verify

```sh
terraform -chdir=terraform/aws plan -detailed-exitcode \
  -var-file=/path/to/legacy/terraform.tfvars
```

It must exit `0`: no changes. Then check that Reducto still answers, for
example through a port-forward to the Reducto service and a request to
`/health`.

Keep `terraform/<cloud>/migration.auto.tfvars`. It holds the values that
keep the legacy shape; change them later as separate, reviewed plans. On GCP
it also holds the database password: keep it mode `0600`, move the value to
your secret store, and never commit the file.

### Azure

`scripts/migrate/azure.sh` reads the legacy state from a file and never
changes it. It splits it into an infrastructure state and a platform state,
pushes them into `terraform/azure-infrastructure` and
`terraform/azure-platform`, and applies the two roots in order.

Before you run it:

- Pull the legacy state into a file and keep the legacy `terraform.tfvars`.
- Configure a new, empty backend for each root and run `terraform init` in
  both. Don't point either root at the legacy backend.
- Sign in with `az login` to an account that can read the AKS cluster
  (`Contributor` is enough; the helper sets `protect_data_resources = false`
  so `CanNotDelete` locks can be enabled later with `Owner`). `kubectl` must
  be installed.

Dry run, from the repository root:

```sh
scripts/migrate/azure.sh --legacy-state /path/to/legacy.tfstate \
  --legacy-tfvars /path/to/legacy/terraform.tfvars
```

It works on copies in a mode-0700 work directory and changes nothing. It
splits the state, checks every legacy resource lands in exactly one root,
writes `migration.auto.tfvars` for each root, imports the `reducto`
namespace in the platform copy, and saves and checks a plan for each root
with `scripts/migrate/assert_plan.py`. It also lists the KEDA objects in the
cluster and stops if any of them isn't Reducto's (see "Complete platform
state adoption" below).

Apply with the same command and `--apply`. After a typed `yes` for each
step, it:

1. pushes the split states into the two empty backends;
2. runs a refresh-only apply of the infrastructure root, which makes the
   `migrations.tf` renames and writes the outputs the platform root reads.
   Nothing in Azure changes;
3. deletes Reducto's KEDA ScaledObjects while AKS's built-in KEDA still
   runs, and applies the infrastructure plan, which turns that KEDA off.
   Reducto's workers keep their current replica count without autoscaling
   until step 5;
4. waits until AKS has removed its KEDA operator and CRDs;
5. plans the platform root again, checks it, and applies it: the KEDA Helm
   release takes over, and the Reducto release recreates its ScaledObjects.

If a run stops partway, run the same command again: it recognizes what an
earlier run pushed or applied and carries on from there. To go back, keep
running the legacy root against its unchanged state and empty both new
roots' states; the helper prints the commands, and you can run it again
from the start afterwards. Once it has deleted Reducto's ScaledObjects, going
back also needs the steps in "Going back after the KEDA handoff" below, and
the helper says which.

Afterwards, once every Reducto ScaledObject is Ready, follow the steps the
helper prints: remove `keda_take_ownership` from the platform root's
`migration.auto.tfvars` and apply that one change, keep
`aks_builtin_keda_enabled = false`, and check that both roots plan with no
changes and `/health` answers.

### Expected updates

The check allows in-place updates; these are the ones that change something.

**AWS** (the other 23 updates are kubectl `field_manager` changes from the
provider swap and Helm values re-rendered with the same content):

- `module.reducto[0].helm_release.reducto`: the chart stays at the legacy
  version, but the values now come from `helm/reducto-values/`, which is
  written for the pinned chart. That turns on ClickStack (a ClickHouse and an
  OpenTelemetry collector in the `reducto` namespace) and rolls the HTTP and
  worker pods. Expected.
- `aws_security_group.reducto_elasticache[0]`: egress narrows from all
  outbound to TCP 6379 between the cache nodes. Intentional; see the
  [legacy parity map](legacy-parity.md).
- `module.eks.module.eks_managed_node_group["system"].aws_eks_node_group.this[0]`:
  without a pin, the AMI release would move from the legacy one to the release
  this repository pins, rolling the system nodes (about 15 minutes). `aws.sh`
  writes `system_node_ami_release_version` from the live state into
  `migration.auto.tfvars` so the cutover does not roll nodes; remove it later
  in a separate plan to roll onto the pinned AMI.

**GCP** (`random_string.db_password[0]` is forgotten by the `removed` block;
`gcp.sh` carries its value over as `database_password`, so the Cloud SQL user's
password doesn't change):

- `module.addon_keda.helm_release.keda[0]`: the KEDA chart moves from the
  legacy 2.15.0 to the 2.18.3 this repository pins (accepted as part of the
  migration).
- `module.reducto.helm_release.reducto` and `module.addon_datadog.helm_release.datadog[0]`:
  the chart versions stay; the values come from `helm/reducto-values/`, which
  turns on ClickStack as on AWS. Expected.
- `module.gke.google_container_cluster.primary`: `min_master_version` is set
  to the running version, so nothing upgrades.
- `module.pg.google_sql_user.default[0]`: only `deletion_policy` changes.
- `module.reducto.kubectl_manifest.backend_config[0]` and
  `kubectl_manifest.monitoring_ns[0]`: the same content re-rendered; the
  BackendConfig keeps its 900 second timeout and 300 second draining.

**Azure infrastructure** (the 4 renames happen in the refresh-only apply that
writes the outputs, so the helper lists them before the plan):

- `azurerm_kubernetes_cluster.main`: AKS's built-in KEDA turns off so the
  KEDA Helm release can take over. Expected. Keep `aks_builtin_keda_enabled =
  false` afterwards: AKS keeps reporting the disabled profile.
- `azurerm_subnet.aks`: the unused `Microsoft.Storage` service endpoint was
  removed from `terraform/azure-infrastructure`, so the subnet no longer
  changes during migration.
- `protect_data_resources`: `azure.sh` writes `protect_data_resources = false`
  into `migration.auto.tfvars` so `Contributor` can complete the migration
  without creating `CanNotDelete` locks; remove it in a follow-up plan with
  `Owner` permissions to turn locks on.

**Azure platform**:

- `module.addon_keda.helm_release.keda[0]`: created, adopting the CRDs AKS's
  KEDA left (`keda_take_ownership = true` for this apply only).
- `module.reducto.helm_release.reducto`: the chart stays at the legacy
  version; the values come from `helm/reducto-values/`, which turns on
  ClickStack as on AWS. Expected.
- `kubectl_manifest.nginx_ingress_controller`: the same manifest, encoded
  with `yamlencode`.
- `module.reducto.kubectl_manifest.namespace`: imported, then Terraform takes
  over its labels.
- After `keda_take_ownership` is removed, one more platform apply changes only
  that flag on the KEDA release.

## Manual migration

The rest of this page is the manual procedure. If you run these commands
yourself, you skip the helper's checks. Then:

- pull and keep a backup of the state before any `terraform state mv`,
  `state rm`, `state push`, `state replace-provider` or `import`;
- never run `apply` or `destroy` with `-auto-approve`; apply only a saved
  plan you've reviewed;
- treat `migration.auto.tfvars` and any file holding `database_password` as
  secrets: keep them mode `0600` and never commit them.

## Before you begin

- Use Terraform 1.11 or newer for AWS. Use the same or newer Terraform version
  when testing and performing the migration.
- Check out the exact legacy revision that last applied the deployment and save
  its `.terraform.lock.hcl`. Record a checksum of the lock file; provider
  upgrades must be reviewed separately when the legacy lock cannot be retained.
- Copy the legacy `terraform.tfvars` and any environment-provided `TF_VAR_*`
  values. Translate them to the new root's variables before planning.
- Keep the legacy and new repositories available until the migration is
  accepted. Do not apply from both after the state addresses are moved.
- Disable automation that can run Terraform against this backend during the
  migration.
- Ensure cloud, Helm registry, and Kubernetes credentials are available. A
  refresh-only plan reads all three control planes.
- Prepare and test the backend-specific recovery procedure, including locking
  and object-version recovery. A generic state-file copy is not a sufficient
  rollback plan.

State and saved plan files contain secrets. Create a restricted directory
outside the repository for every artifact in this guide, for example:

```sh
umask 077
export MIGRATION_DIR="$(mktemp -d "${TMPDIR:-/tmp}/reducto-migration.XXXXXX")"
```

Move the completed artifacts into approved encrypted storage and securely
remove the temporary directory when the migration is closed. Never commit state
or saved plans.

The new roots are `terraform/aws`, `terraform/gcp`,
`terraform/azure-infrastructure`, and `terraform/azure-platform`. AWS and GCP
retain one state boundary. Azure intentionally splits the legacy combined state
into infrastructure and platform states; follow the Azure-specific partitioning
procedure below before using the normal two-stage wrapper.

## Back up and identify the state

The safest first cutover keeps the existing backend bucket, key or prefix, and
Terraform workspace. Moving the backend and changing resource addresses at the
same time makes rollback and diagnosis unnecessarily difficult.

1. In the legacy repository, initialize the production backend and select the
   production workspace.

   ```sh
   terraform init -reconfigure
   terraform workspace show
   terraform state pull > "$MIGRATION_DIR/legacy-before-migration.tfstate"
   terraform state list | sort > "$MIGRATION_DIR/legacy-before-migration.addresses"
   terraform providers > "$MIGRATION_DIR/legacy-before-migration.providers"
   ```

2. Store `legacy-before-migration.tfstate` in an encrypted, access-controlled
   location. Terraform state contains database passwords, service-account keys,
   Helm credentials, and other secrets.

3. Create an empty disposable backend at a different bucket/key or prefix, with
   equivalent locking. From the selected legacy workspace use `terraform state
   pull`, then initialize the matching workspace in the isolated backend and
   use `terraform state push` there. Do not raw-copy backend objects: workspace
   layouts vary and doing so can select the wrong state. Verify the copied
   lineage, serial, and sorted address list before any move. Never test state
   moves against production.

   The copied state still points at production resources. It is suitable for
   rehearsing state operations and read-only plans only. Never apply it. Apply
   certification requires a representative non-production deployment.

4. In the applicable new root, configure the same backend settings as the
   selected test state. AWS and GCP provide backend examples. Azure uses the
   separate backend procedure in its section below. Then:

   ```sh
   terraform init -reconfigure
   terraform workspace select WORKSPACE
   terraform state pull > "$MIGRATION_DIR/test-before-moves.tfstate"
   terraform state list | sort
   ```

   `-reconfigure` is intentional when only the working directory changes. Do
   not use `-migrate-state` unless the backend location itself is also changing.
   If a backend move is required, complete and verify it as a separate operation
   before following this guide.

The source addresses below reflect the committed legacy configurations. Always
compare them with the captured `legacy-before-migration.addresses`; optional
resources and module internals vary by input values and historical module
versions. Skip a move when its source address is not present. Never invent a
source address.

Before every `terraform state mv` or `terraform state rm` below, run the same
command with `-dry-run` and inspect its exact match. Use a nonzero lock timeout,
for example `-lock-timeout=5m`, for the actual command. The examples omit these
flags so the source and destination addresses remain easy to compare.

## Cloud-wide ingress and Kubernetes-version choices

Ingress is not implemented the same way in all three legacy repositories. Keep
these choices separate from state adoption and do not treat a controller change
as a harmless Terraform address move:

| Cloud | Legacy path | Consolidated path | Migration risk |
| --- | --- | --- | --- |
| AWS | Community `ingress-nginx` Helm release with an internal NLB | Same controller and internal NLB pattern | Low; compare rendered values and preserve the existing NLB/DNS target |
| GCP | GKE `gce-internal` Ingress plus `BackendConfig` | Same managed GCE path by default; community `ingress-nginx` with a GKE internal L4 load balancer is opt-in | Low for default migration; high if nginx is selected |
| Azure | AKS application-routing `NginxIngressController` with class `nginx-internal` | Same AKS-managed controller and class | Low to medium; preserve the frontend ID for Private Link and review CRD/annotation diffs |

For GCP, keep `enable_ingress_nginx = false` for the ownership plan and for
steady-state migrations unless a controller migration is intentional. The
consolidated root now creates the matching `reducto-backendconfig` before the
Helm release, so the default preserves the legacy GCE internal ingress behavior
for both migrated and fresh installations. Enable ingress-nginx only in a
separate saved plan after the new load balancer is healthy, DNS has moved, and
the old GCE path is retained for rollback. AWS and Azure do not need a
controller swap during migration.

The version wording is also easy to mix up: EKS is AWS, while AKS is Azure.
Capture the running control-plane version before the first plan and keep it
unchanged during state adoption:

```sh
# AWS / EKS
aws eks describe-cluster --name "$CLUSTER_NAME" \
  --query 'cluster.version' --output text

# GCP / GKE
gcloud container clusters describe "$CLUSTER_NAME" --region "$REGION" \
  --format='value(currentMasterVersion)'

# Azure / AKS
az aks show --resource-group "$RESOURCE_GROUP" --name "$CLUSTER_NAME" \
  --query kubernetesVersion --output tsv
```

The consolidated AWS root currently keeps EKS at `1.35`, matching the legacy
root and its versioned EKS add-ons. Do not change that pin as part of migration;
upgrade the control plane and add-ons as a separate compatibility operation.
The consolidated GCP root exposes `kubernetes_version`, defaulting to `latest`
to preserve the legacy root's behavior; set it to the captured live version for
migration. The consolidated Azure infrastructure root already exposes
`kubernetes_version`; set it explicitly to the captured AKS version (the legacy
default was `1.30`) for migration. Do not leave Azure at `null` during the first
ownership plan, because that selects AKS's stable automatic upgrade behavior and
can combine a version upgrade with state adoption.

## AWS address moves

The legacy AWS root names the RDS Proxy security group `rds_proxy`, while new
consolidated installations use a cluster-prefixed name. During state adoption,
set `rds_proxy_security_group_name = "rds_proxy"`; otherwise AWS treats the
name change as a replacement and the proxy is modified to use a new security
group. Keep the compatibility value through the migration observation window.
Rename it later only as a separate reviewed maintenance change.

The consolidated AWS root and its shared modules use the maintained
`alekc/kubectl` provider. Before moving resource addresses, replace the legacy
provider identity in the disposable state copy:

```sh
terraform state replace-provider \
  'registry.terraform.io/gavinbunney/kubectl' \
  'registry.terraform.io/alekc/kubectl'
```

Review and approve this only in the isolated rehearsal backend first. The
command changes provider references in state; it does not recreate the managed
Kubernetes objects.

Core AWS addresses are unchanged, including the VPC, EKS, RDS, RDS Proxy, S3,
IAM, load-balancer controller, GPU, vLLM, and OpenTelemetry resources. Several
Kubernetes add-ons now use conditional count indexes even though their live
object names are unchanged. Move only the following addresses that exist in
the deployment's state:

For the first ownership plan, preserve the legacy add-on shape explicitly:
set `enable_ingress_nginx`, `enable_cert_manager`, `enable_prometheus`,
`enable_otel_collector`, GPU, and vLLM inputs to match the legacy state. When
OpenTelemetry is enabled, also supply the existing `otel_datadog_api_key`;
the consolidated root deliberately rejects an enabled collector without it.
Capture the effective release values with `helm get values --all` before the
freeze and compare them with the consolidated render. Input-file similarity is
not enough because both roots layer generated values over checked-in YAML.

The updated legacy and consolidated AWS roots also intentionally share the
five managed-cache addresses: `random_password.elasticache_auth_token[0]`,
`aws_elasticache_subnet_group.reducto[0]`,
`aws_elasticache_parameter_group.reducto[0]`,
`aws_security_group.reducto_elasticache[0]`, and
`aws_elasticache_replication_group.reducto[0]`. Set
`enable_elasticache = true` and copy the legacy engine version, node type,
replica count, port, retention, and apply-immediately inputs into the
consolidated migration configuration. Those addresses require no move; a plan
to replace the replication group or token is a hard stop.

The Valkey 8 parameter group retains the legacy `${cluster_name}-valkey8`
name and enforces `maxmemory-policy = noeviction`. Preserve its existing state
address when present. Older deployments without this resource will create and
attach the parameter group; review that change under the existing maintenance
window policy. Do not remove an adopted parameter group from state or accept
its destruction as part of the migration.

```sh
terraform state mv \
  'helm_release.reducto[0]' \
  'module.reducto[0].helm_release.reducto'

terraform state mv \
  'helm_release.keda' \
  'module.addon_keda.helm_release.keda[0]'

terraform state mv \
  'helm_release.karpenter-crd' \
  'helm_release.karpenter_crd'

terraform state mv \
  'kubectl_manifest.telegraf' \
  'kubectl_manifest.telegraf_secret[0]'

terraform state mv \
  'kubectl_manifest.telegraf_sm' \
  'kubectl_manifest.telegraf_service_monitor[0]'

terraform state mv \
  'helm_release.ingress_nginx' \
  'helm_release.ingress_nginx[0]'

terraform state mv \
  'helm_release.cert_manager' \
  'helm_release.cert_manager[0]'

terraform state mv \
  'kubectl_manifest.cloudflare_api_secret' \
  'kubectl_manifest.cloudflare_api_secret[0]'

terraform state mv \
  'kubectl_manifest.cluster_issuer_staging' \
  'kubectl_manifest.cluster_issuer_staging[0]'

terraform state mv \
  'kubectl_manifest.cluster_issuer' \
  'kubectl_manifest.cluster_issuer[0]'

terraform state mv \
  'kubectl_manifest.monitoring_ns' \
  'kubectl_manifest.monitoring_ns[0]'

terraform state mv \
  'helm_release.prometheus_crds' \
  'helm_release.prometheus_crds[0]'

terraform state mv \
  'helm_release.kube_prometheus_stack' \
  'helm_release.kube_prometheus_stack[0]'

terraform state mv \
  'helm_release.telegraf' \
  'helm_release.telegraf[0]'
```

Run only the moves whose source exists and whose matching add-on remains
enabled. A direct plan from an uncounted legacy address to a newly count-indexed
address otherwise proposes a destroy/create even though the live object name
is unchanged.

When Datadog is enabled, its secret and Helm release moved into a shared module:

```sh
terraform state mv \
  'kubectl_manifest.datadog_secret[0]' \
  'module.addon_datadog.kubectl_manifest.datadog_secret[0]'

terraform state mv \
  'helm_release.datadog[0]' \
  'module.addon_datadog.helm_release.datadog[0]'
```

The shared Reducto module now manages the existing `reducto` namespace as a
`kubectl_manifest`. The legacy AWS Helm release created that namespace but did
not record it as a separate Terraform resource. First require
`kubectl get namespace reducto` to succeed against the expected cluster. If the
namespace is absent, stop and investigate the legacy release; do not create a
replacement namespace as part of state adoption. Then import it using the
provider's double-slash ID format:

```sh
terraform import \
  'module.reducto[0].kubectl_manifest.namespace' \
  'v1//Namespace//reducto'
```

Confirm the import in the disposable state first; do not allow a plan to replace
or delete the namespace.

The AWS root remains the sole owner of the `monitoring` namespace at
`kubectl_manifest.monitoring_ns[0]`; `module.addon_datadog` is configured with
`manage_namespace = false`. A legacy AWS migration therefore requires no
namespace move into the Datadog module. The uncounted legacy root address still
must move to the count-indexed root address as shown above.

An environment that already applied an earlier revision of this consolidated
repository may contain the obsolete duplicate address
`module.addon_datadog.kubectl_manifest.monitoring_ns[0]`. Inspect state before
planning. If both the module and root addresses exist, back up state and forget
only the obsolete module address:

```sh
terraform state rm \
  'module.addon_datadog.kubectl_manifest.monitoring_ns[0]'
```

This does not delete the live namespace; the root address continues to own it.
If only the obsolete module address exists, move it to
`kubectl_manifest.monitoring_ns[0]` instead of removing it:

```sh
terraform state mv \
  'module.addon_datadog.kubectl_manifest.monitoring_ns[0]' \
  'kubectl_manifest.monitoring_ns[0]'
```

Never run either command without first confirming the exact addresses with
`terraform state list`.

## GCP address moves

GCP keeps a single state boundary. Before touching the live backend, use the
captured legacy inputs to make the consolidated root describe the same project,
region, network and resource names. Keep `deletion_protection` at its current
value. Disable optional consolidated-only components for the first ownership
plan unless they are part of the reviewed cutover; enabling ingress-nginx,
cert-manager, Prometheus, OpenTelemetry, GPU or vLLM at the same time obscures
state-adoption defects.

Use the same provider selections that produced the rehearsal plan. If the
legacy repository has no lock file, create and archive one before the final
legacy refresh; do not combine an unbounded provider upgrade with the state
moves. Compare `terraform providers` before and after the moves. The addition
of the `google-beta` provider configuration alone does not require a state
provider replacement.

Move the renamed Cloud NAT module as a whole. This preserves all child resource
addresses regardless of how many the module version created:

```sh
terraform state mv 'module.cloud-nat' 'module.cloud_nat'
```

Move the renamed service-account resources:

```sh
terraform state mv \
  'google_service_account.service_account' \
  'google_service_account.reducto'

terraform state mv \
  'google_service_account_key.service_account_key' \
  'google_service_account_key.reducto'
```

Move KEDA and Reducto into their shared modules:

```sh
terraform state mv \
  'helm_release.keda' \
  'module.addon_keda.helm_release.keda[0]'

terraform state mv \
  'kubectl_manifest.namespace' \
  'module.reducto.kubectl_manifest.namespace'

terraform state mv \
  'helm_release.reducto' \
  'module.reducto.helm_release.reducto'
```

When legacy Datadog is enabled, move its secret and release into the shared
module. The legacy monitoring namespace already uses the consolidated root
address and requires no move:

```sh
terraform state mv \
  'kubectl_manifest.datadog_secret[0]' \
  'module.addon_datadog.kubectl_manifest.datadog_secret[0]'

terraform state mv \
  'helm_release.datadog[0]' \
  'module.addon_datadog.helm_release.datadog[0]'
```

When `enable_ingress_nginx = false`, move the legacy BackendConfig into the
shared Reducto module, where the consolidated root now owns the same object:

```sh
terraform state mv \
  'kubectl_manifest.backend_config' \
  'module.reducto.kubectl_manifest.backend_config[0]'
```

Run the move with `-dry-run` first and verify that the resulting plan preserves
the 900-second timeout and 300-second connection-draining settings. If a
separate ingress migration later selects nginx, remove the BackendConfig from
state only in that reviewed plan; forgetting it does not delete the live object.

All other legacy GCP top-level addresses are unchanged, including `module.gke`,
`module.network`, `module.private_service_access`, `module.pg`, the router,
bucket, HMAC key, API key, IAM members, project services, and non-password
random values.

Historical legacy revisions generated the database credential with the
non-sensitive `random_string.db_password` resource. The updated legacy root
keeps the same generator behind `count`, at `random_string.db_password[0]`,
while the consolidated root uses a count-indexed sensitive generator for new
deployments.
The consolidated root accepts `database_password` specifically to preserve an
existing credential across either legacy state shape. Inside the mode-`0700`
rehearsal directory, extract the legacy result without printing it, place it in
a mode-`0600` auto-tfvars file as `database_password`, verify the file is
excluded from version control, and then forget only the generator address that
actually exists in the copied state:

```sh
terraform state rm 'random_string.db_password'
# Updated legacy root:
terraform state rm 'random_string.db_password[0]'
```

Do not generate or rotate the password during ownership adoption. The saved
consolidated plan must show no Cloud SQL user password change and no database
replacement. Delete the temporary secret file after the cutover has been
verified and the value is stored in the approved secret-management path.

If the legacy deployment has the optional managed Memorystore resource, its
address is intentionally shared with the consolidated root and requires no
move. Confirm its exact address in both configurations before planning; do not
import a second Terraform owner for the same Redis instance.

For an updated legacy deployment, that address is
`google_redis_instance.reducto[0]`. Set `enable_managed_redis = true` in the
consolidated migration configuration and preserve `managed_redis_tier`,
`managed_redis_memory_size_gb`, and `managed_redis_version`. Both roots derive
the name from `${cluster_name}-redis` and use Private Service Access, Redis
AUTH, and server-authenticated TLS. Any plan to replace the instance, disable
authentication or encryption, change its network, or expose its auth string is
a hard stop.

With chart `1.12.2`, set `mount_managed_redis_ca = false`. The consolidated
root then retains the shared Memorystore address without passing `REDIS_URL` to
the chart. Do not enable application consumption until a chart release with
`redis.tls.*` support is pinned and its private-CA mount is verified.

When the legacy deployment already consumes Memorystore, its state contains the
`reducto-redis-ca` Secret at `kubectl_manifest.redis_ca[0]`. Move it into the
shared Reducto module:

```sh
terraform state mv \
  'kubectl_manifest.redis_ca[0]' \
  'module.reducto.kubectl_manifest.redis_ca[0]'
```

The consolidated root must also consume Memorystore: keep
`enable_managed_redis = true` and a chart pin of `1.12.3` or newer, and leave
`mount_managed_redis_ca` unset or `true`. Otherwise the plan deletes the Secret
the running pods mount.

### GCP copied-state rehearsal and cutover

Perform the generic backup procedure above, then rehearse these commands only
against the isolated state copy. Run every move with `-dry-run` first and save
the sorted address lists before and after:

```sh
terraform state mv -dry-run 'module.cloud-nat' 'module.cloud_nat'
terraform state mv -dry-run \
  'google_service_account.service_account' \
  'google_service_account.reducto'
terraform state mv -dry-run \
  'google_service_account_key.service_account_key' \
  'google_service_account_key.reducto'
terraform state mv -dry-run \
  'helm_release.keda' \
  'module.addon_keda.helm_release.keda[0]'
terraform state mv -dry-run \
  'kubectl_manifest.namespace' \
  'module.reducto.kubectl_manifest.namespace'
terraform state mv -dry-run \
  'helm_release.reducto' \
  'module.reducto.helm_release.reducto'
# When Datadog is enabled:
terraform state mv -dry-run \
  'kubectl_manifest.datadog_secret[0]' \
  'module.addon_datadog.kubectl_manifest.datadog_secret[0]'
terraform state mv -dry-run \
  'helm_release.datadog[0]' \
  'module.addon_datadog.helm_release.datadog[0]'
# When the legacy deployment consumes Memorystore:
terraform state mv -dry-run \
  'kubectl_manifest.redis_ca[0]' \
  'module.reducto.kubectl_manifest.redis_ca[0]'
```

After the matching actual moves, perform the BackendConfig move above when the
consolidated root keeps native GCE ingress. If the reviewed plan intentionally
selects nginx instead, save the live BackendConfig manifest and forget it from
the rehearsed state; do not delete it from Kubernetes until the nginx load
balancer, DNS, and rollback window have been verified.

For the first ownership plan set `enable_ingress_nginx = false` and
`enable_cert_manager = false`. This selects the checked-in `gcp-legacy.yaml`
overlay and the module-owned `BackendConfig`, preserving the GCE internal
ingress class and its timeout/draining behavior. Do not combine an optional
ingress-controller installation, certificate issuance, DNS movement, and state
adoption in one plan.

Before planning, archive `terraform providers`, the lock files, and
`helm get values reducto -n reducto --all`. Render the consolidated chart with
the same chart version and compare its effective values; generated database,
storage, identity, Datadog, and ingress values are part of the comparison.
Provider version changes can produce metadata-only differences, so classify
each diff by live API effect instead of accepting it solely because Terraform
labels it an in-place update.

Run a refresh-only plan first, then a normal saved plan with sensitive plan
artifacts stored under the mode-`0700` migration directory. The first plan may
create consolidated-only Kubernetes addons and update the adopted Helm release
only when those changes are explicitly included in the cutover. It must not
replace or destroy any of the following:

- the GKE cluster or any existing node pool;
- the VPC, subnets, router, NAT, private-service-access range or connection;
- the Cloud SQL instance, database, user, or generated password;
- the GCS bucket, service account or key, HMAC key, IAM grants, or API key;
- the managed Memorystore instance, when enabled; or
- the Reducto namespace or Helm release.

Any unplanned replacement or destroy is a hard stop. Also stop for a provider
schema decode error, an unexpected project or region, an address-count mismatch,
loss of backend locking, inability to refresh GKE/Kubernetes objects, a secret
appearing in logs, or a plan that changes network CIDRs, database availability,
deletion protection, or Redis connectivity. Do not work around a hard stop with
`-target` or `-refresh=false`.

For the real cutover, freeze legacy Terraform automation and application writes,
take a fresh backend-versioned state backup, verify its checksum and lineage,
repeat the exact rehearsed operations, and apply only the reviewed saved plan.
Validate GKE and all Reducto rollouts, `/health`, Cloud SQL, GCS
upload/download/delete, Vision, KEDA, ingress, and—when enabled—Redis private
DNS/routing plus authenticated TLS `PING`. Then require a no-change plan before
transferring operational ownership to this repository.

After the adopted root produces a no-change plan, perform an optional ingress
migration as a separate saved plan: set `enable_ingress_nginx = true`, wait for
the new internal load balancer and application probes, move DNS, and retain the
GCE ingress plus `BackendConfig` for the rollback window. Enable cert-manager in
that plan only if public DNS01 TLS is also intended. Delete the old ingress
objects only after rollback is closed.

For disposable teardown, Cloud SQL can retain its private-service producer
resources for up to four days after the instance disappears. During that
window, deletion of the Service Networking connection fails with "producer
services are still using this connection." Do not delete the VPC Network
Peering directly or forget the remaining Terraform objects. Preserve the
protected state and retry after the advertised producer route disappears; if
the entire project is exclusively disposable, project deletion is the only
immediate full-cleanup path.

Rollback before apply by restoring the versioned pre-move state and resuming the
legacy repository. After apply, state rollback alone is unsafe: use the reviewed
reverse application/ingress procedure or roll forward from the consolidated
root. Keep the old load balancer, DNS target, and `BackendConfig` until the
observation window ends. For disposable certification, destroy from the new
root only after the no-change plan; then independently verify empty Terraform
state and no prefixed GKE, SQL, Memorystore, network, load-balancer, bucket,
service-account, key, or API-key residue.

### GCP topology changes to review

The new GCP root is not only an address refactor. Its defaults add Prometheus
and its Kubernetes objects; cert-manager is an explicit opt-in, and KEDA and
the Reducto chart versions are newer. The default Reducto ingress now preserves
the GCE internal ingress/`BackendConfig` path; nginx is an explicit alternative
that changes the controller, load balancer, health checks, and DNS target. Treat
that nginx selection as a deliberate application migration, not state-address
noise. Verify load-balancer reachability, TLS, DNS, firewall rules, and rollback
before applying it to production.

The GCP root is the sole owner of the `monitoring` namespace at
`kubectl_manifest.monitoring_ns[0]`; its Datadog module uses
`manage_namespace = false`. The updated legacy GCP root manages the namespace
at that same address whenever Datadog is enabled, so it remains in state
without a move. Only legacy deployments that never enabled Datadog or monitoring
should see the namespace as an expected create.

An environment that applied an earlier consolidated revision may have the
obsolete duplicate address
`module.addon_datadog.kubectl_manifest.monitoring_ns[0]`. If both module and root
addresses exist, back up state and remove only the module address; the root
address retains ownership:

```sh
terraform state rm \
  'module.addon_datadog.kubectl_manifest.monitoring_ns[0]'
```

If only the module address exists, move it to the root address instead:

```sh
terraform state mv \
  'module.addon_datadog.kubectl_manifest.monitoring_ns[0]' \
  'kubectl_manifest.monitoring_ns[0]'
```

Confirm the state shape before choosing either operation.

## Azure split-state migration

The legacy Azure repository stored the resource group, network, AKS, data
services, Kubernetes objects, Helm release, and Private Link in one state. The
new architecture uses two state boundaries:

- `terraform/azure-infrastructure` owns Azure resources that can exist before
  the Kubernetes API is reachable.
- `terraform/azure-platform` owns Kubernetes/Helm resources and the Private
  Link Service that depends on the ingress load balancer.

Do **not** point both new roots at the legacy backend and run apply. Do **not**
leave the same live object in both new states. Partition an offline state copy,
prove the procedure in disposable backends, and only then repeat the exact
steps during the production freeze.

The legacy setup documented `terraform init`, `terraform plan`, and `terraform
apply` in one root, with local state as its development default. Its backend
file was only a commented AzureRM example. Kubernetes/Helm providers depended
on AKS from the same apply, Private Link raced creation of the AKS-managed load
balancer, and destroy required manually editing `prevent_destroy` blocks. The
new split exists to remove those lifecycle assumptions; migration must preserve
the live resource identities while changing their state ownership.

Map the legacy inputs to the two new roots before generating any plan. Do not
assume equal defaults imply equal effective configuration:

| Legacy input | New root and input |
| --- | --- |
| `name`, `subscription_id`, `resource_group_name`, `location`, network, AKS, PostgreSQL, Storage, Vision, Redis, and protection settings | `azure-infrastructure` inputs with the same names |
| `reducto_helm_chart` | `azure-platform.reducto_helm_chart_oci` |
| `reducto_helm_chart_version`, registry credentials, `helm_release_timeout` | `azure-platform` inputs with the same names |
| `enable_private_link_service`, frontend selection, and platform KEDA/Datadog settings | `azure-platform` inputs |
| infrastructure endpoints and credentials | Generated `platform_config` and `platform_secrets` handoff; do not copy them manually into checked-in tfvars |

Archive the legacy provider selections and lock file. Initialize each new root
with its checked-in lock file only in the disposable rehearsal backends first,
and review provider-driven state/schema changes before the production freeze.

### Partition the offline Azure state

Starting from the securely pulled legacy backup, make one working copy for the
infrastructure state. The first cross-state move creates the platform state:

```sh
cp "$MIGRATION_DIR/legacy-before-migration.tfstate" \
  "$MIGRATION_DIR/azure-infrastructure.tfstate"

terraform state mv \
  -state="$MIGRATION_DIR/azure-infrastructure.tfstate" \
  -state-out="$MIGRATION_DIR/azure-platform.tfstate" \
  'kubectl_manifest.nginx-ingress-controller' \
  'kubectl_manifest.nginx_ingress_controller'

terraform state mv \
  -state="$MIGRATION_DIR/azure-infrastructure.tfstate" \
  -state-out="$MIGRATION_DIR/azure-platform.tfstate" \
  'helm_release.reducto' \
  'module.reducto.helm_release.reducto'
```

When Private Link exists and remains enabled, move it and its data source to the
platform state at their conditional addresses:

```sh
terraform state mv \
  -state="$MIGRATION_DIR/azure-infrastructure.tfstate" \
  -state-out="$MIGRATION_DIR/azure-platform.tfstate" \
  'data.azurerm_lb.kubernetes_internal' \
  'data.azurerm_lb.kubernetes_internal[0]'

terraform state mv \
  -state="$MIGRATION_DIR/azure-infrastructure.tfstate" \
  -state-out="$MIGRATION_DIR/azure-platform.tfstate" \
  'azurerm_private_link_service.reducto' \
  'azurerm_private_link_service.reducto[0]'
```

Skip absent optional addresses. If Private Link is deliberately disabled, keep
its legacy resource in a quarantined copy until deletion is separately approved;
do not silently discard ownership during the split. The old
`data.azurerm_kubernetes_cluster.default` is refresh-only provider bootstrap
data and has no destination; remove that data-source address from the offline
infrastructure state after confirming it is present:

```sh
terraform state rm \
  -state="$MIGRATION_DIR/azure-infrastructure.tfstate" \
  'data.azurerm_kubernetes_cluster.default'
```

The Azure cloud resources remain in the infrastructure working state. Rename
the addresses that changed there:

```sh
terraform state mv \
  -state="$MIGRATION_DIR/azure-infrastructure.tfstate" \
  'azurerm_private_dns_zone.onprem' \
  'azurerm_private_dns_zone.reducto'

terraform state mv \
  -state="$MIGRATION_DIR/azure-infrastructure.tfstate" \
  'azurerm_private_dns_zone_virtual_network_link.onprem' \
  'azurerm_private_dns_zone_virtual_network_link.reducto'

terraform state mv \
  -state="$MIGRATION_DIR/azure-infrastructure.tfstate" \
  'random_password.administrator_password' \
  'random_password.administrator'

terraform state mv \
  -state="$MIGRATION_DIR/azure-infrastructure.tfstate" \
  'azurerm_postgresql_flexible_server_configuration.pgbouncer_enabled[0]' \
  'azurerm_postgresql_flexible_server_configuration.pgbouncer[0]'

```

Skip the PgBouncer move when it was disabled. The updated legacy and
consolidated roots both retain the uncounted `azurerm_subnet.redis` address even
when Managed Redis is disabled, so the subnet requires no move and must remain
owned. The other updated-legacy Managed Redis addresses already match the
consolidated infrastructure addresses. Run every command with `-dry-run` first.
The `-state` and `-state-out` flags operate on local files only; keep the files
and automatically generated backups inside the restricted migration directory.

Compare the sorted union of the two resulting address lists with the legacy
list. Every managed resource must occur exactly once. Then push each file to a
different empty disposable backend and verify lineage, serial, and addresses
before refreshing. Rehearse backend-specific push and recovery commands with
the storage administrator; `terraform state push -force` is not a routine
solution to a lineage mistake.

The new infrastructure outputs are not present in legacy state. In the
infrastructure root, run and review a saved refresh-only plan, then apply that
saved plan to write the non-secret `platform_config` and sensitive
`platform_secrets` outputs into the infrastructure state without changing live
resources:

```sh
terraform plan -refresh-only -out="$MIGRATION_DIR/azure-infra-refresh.tfplan"
terraform show "$MIGRATION_DIR/azure-infra-refresh.tfplan"
terraform apply "$MIGRATION_DIR/azure-infra-refresh.tfplan"
```

The wrapper can generate its temporary platform handoff only after those
outputs exist. Never print or persist `platform_secrets` outside approved
encrypted storage.

### Complete platform state adoption

The shared Reducto module separately manages the existing `reducto` namespace.
The legacy Helm release created it without a Terraform address. Initialize the
platform root against its disposable backend, supply the platform variables and
the infrastructure handoff, and import:

```sh
terraform import \
  'module.reducto.kubectl_manifest.namespace' \
  'v1//Namespace//reducto'
```

Confirm that the import does not replace or delete the namespace. The platform
root also refreshes `data.azurerm_kubernetes_cluster.main` and the internal load
balancer frontend; those data sources do not represent new managed resources.

Pin the exact existing load-balancer frontend ID for the first migration plan:

```hcl
# Migration-only: copy the ID from the adopted Private Link Service state or
# `az network lb frontend-ip show`; do not guess or select a different frontend.
internal_load_balancer_frontend_id = "/subscriptions/.../loadBalancers/kubernetes-internal/frontendIPConfigurations/..."
```

This prevents an unrelated ingress manifest update from deferring frontend
discovery until apply and making the Private Link Service look replaceable.
The ID must equal the frontend already referenced by the adopted service. Stop
if the resulting plan still replaces Private Link. After the migration has a
clean no-change plan, remove this migration-only input in a separate reviewed
plan only when normal frontend discovery resolves to the same ID.

The legacy `enable_keda` flag enabled AKS's built-in workload autoscaler profile;
it did not manage a KEDA Helm release. For the reviewed infrastructure
migration apply, set `aks_builtin_keda_enabled = false` so AKS removes that
profile. Keep this migration-only value through the KEDA settle gate and the
first platform apply. The platform plan creates
`module.addon_keda.helm_release.keda[0]` when `enable_keda = true`. Verify that
only one KEDA installation is active and test every Reducto scaled object.
AKS can leave the KEDA CRDs annotated as the old `aks-managed-keda` Helm
release after the add-on deployments are removed. For the first reviewed
platform migration apply only, set `keda_take_ownership = true` so Helm adopts
those CRDs instead of failing ownership validation. Confirm the resulting KEDA
release owns the CRDs, then return the variable to its default `false`; do not
use the switch to take over an unrelated operator installation.

Do not start the platform apply while AKS is still deleting its managed KEDA
objects. After the infrastructure apply reports `workloadAutoScalerProfile.keda.enabled`
as false, wait until the `kube-system` KEDA deployments are gone and the KEDA
CRDs have either all disappeared or stopped changing. Starting Helm during the
asynchronous deletion can fail even with ownership adoption because AKS may
delete a CRD after Helm has begun reconciling it. Generate a new saved platform
plan only after this gate has settled.

AKS removes its KEDA operator before it removes the custom resources. A
`ScaledObject` that still exists then keeps `finalizer.keda.sh`, its CRD remains
`Terminating`, and no operator remains to clear the finalizer. Every legacy
install with `enable_keda = true` has the Reducto worker `ScaledObject`, so
this is what happens unless it's removed first: `scripts/migrate/azure.sh`
deletes Reducto's KEDA objects just before the infrastructure apply, while
AKS's operator can still clear their finalizers, and the platform apply
recreates them under the KEDA Helm release. It stops if the cluster has any
other KEDA object. When migrating by hand, delete Reducto's objects the same
way first:

```sh
kubectl delete scaledobjects.keda.sh --namespace reducto \
  -l release=reducto --wait --timeout=5m
```

If a CRD is stuck anyway, the procedure below clears it. Inspect the
specific objects before intervening:

```sh
kubectl get deployments -n kube-system -o name | grep -i keda || true

kubectl get crd scaledobjects.keda.sh -o json |
  jq '{
    deletionTimestamp: .metadata.deletionTimestamp,
    finalizers: .metadata.finalizers,
    conditions: .status.conditions
  }'

kubectl get scaledobjects.keda.sh --all-namespaces -o json |
  jq -r '.items[] |
    [
      .metadata.namespace,
      .metadata.name,
      (.metadata.deletionTimestamp // ""),
      ((.metadata.finalizers // []) | join(","))
    ] | @tsv'
```

Wait when an AKS KEDA deployment still exists or the objects are continuing to
change. If the operator is gone, the CRD is terminating, and a terminating
`ScaledObject` that belongs to this Reducto installation is blocked only by
`finalizer.keda.sh`, first verify that the Reducto worker deployment has enough
fixed replicas for the migration window. Then clear the orphaned finalizer on
that exact namespaced object:

```sh
kubectl patch scaledobject.keda.sh SCALED_OBJECT_NAME \
  --namespace REDUCTO_NAMESPACE \
  --type=merge \
  --patch '{"metadata":{"finalizers":[]}}'

kubectl wait --for=delete crd/scaledobjects.keda.sh --timeout=5m
```

Do not remove the CRD's `customresourcecleanup.apiextensions.k8s.io` finalizer,
do not patch unrelated scaled objects, and do not use this procedure while an
operator is still reconciling them. Clearing the object finalizer permits its
deletion and creates a temporary autoscaling gap. Keep the application at safe
fixed capacity and proceed directly to the reviewed platform apply so the
consolidated KEDA and Reducto releases recreate the CRD and `ScaledObject`.

After the apply, confirm that every KEDA CRD is owned by the new release and
that each Reducto `ScaledObject` is Ready:

```sh
kubectl get crd -o json |
  jq -r '.items[] |
    select(.metadata.name | test("keda.sh$")) |
    [
      .metadata.name,
      (.metadata.annotations["meta.helm.sh/release-name"] // ""),
      (.metadata.annotations["meta.helm.sh/release-namespace"] // "")
    ] | @tsv'

kubectl get scaledobjects.keda.sh --namespace REDUCTO_NAMESPACE -o json |
  jq -r '.items[] |
    [
      .metadata.name,
      ([.status.conditions[]? |
        select(.type == "Ready") |
        .status][0] // "")
    ] | @tsv'
```

Every listed CRD must name the expected KEDA release and namespace, and every
expected scaled object must report `Ready=True`, before restoring
`keda_take_ownership = false` and applying the resulting platform plan, which
only changes that flag on the KEDA release. Keep `aks_builtin_keda_enabled =
false` in the infrastructure tfvars: once disabled, AKS keeps reporting the
workload autoscaler profile with KEDA off, so removing the value (or setting it
to `null`) plans a change on every run. Both roots must then produce an exact
no-change plan.

#### Going back after the KEDA handoff

The legacy state is never changed, so until the infrastructure apply, going
back only means emptying the two new roots' states. Once Reducto's
`ScaledObject`s have been deleted or AKS's KEDA is off, the cluster has
changed too, and `scripts/migrate/azure.sh` says so in the rollback it
prints:

- **The `ScaledObject`s were deleted, nothing else.** Redeploy the Reducto
  release's revision, which recreates them under AKS's KEDA:
  `helm rollback reducto REVISION --namespace reducto`. The helper prints
  `REVISION`, the one the legacy state records.
- **AKS's KEDA is off too.** Empty the new roots' states, review and apply
  the legacy root's plan, which turns AKS's KEDA back on, wait for its
  deployments in `kube-system`, then run the same `helm rollback`.
- **The platform apply ran.** KEDA now runs from the KEDA Helm release, and
  the Reducto release has been upgraded by the new root. This isn't scripted;
  contact Reducto before going back. In outline, it's the handoff in reverse:
  delete Reducto's `ScaledObject`s while the KEDA Helm release still runs,
  `helm uninstall keda --namespace keda-system` (which also removes the KEDA
  CRDs), then the legacy apply and `helm rollback` above.

Datadog is new to Azure. An empty `datadog_api_key` creates nothing. Setting it
adds the monitoring namespace, secret, and release under
`module.addon_datadog`; there is no legacy state mapping.

Prometheus is also new to the consolidated Azure platform root and is enabled
by default for fresh installations. Because the legacy Azure repository did
not own this stack, set `enable_prometheus = false` for the first platform
ownership plan unless its creation is part of the reviewed cutover. Roll it out
in a separate saved plan after the AKS system pool has enough capacity, then
verify the CRDs, Prometheus, Alertmanager, PVCs, and alert routing. Customers
with an authoritative external monitoring stack can keep the opt-out.

After both disposable backends are prepared, configure
`AZURE_INFRA_VAR_FILE`, `AZURE_PLATFORM_VAR_FILE`, and the two backend config
environment variables described in the [Azure install guide](install/azure.md).
`make azure-plan` must show an independently reviewable infrastructure plan and
then a platform plan. Do not use the one-shot `make azure-apply` for the KEDA
handoff: apply the reviewed infrastructure plan, wait through the KEDA settle
gate and any narrowly scoped recovery above, generate a fresh platform plan,
and only then apply the platform root. The one-shot wrapper remains appropriate
for fresh installations where there is no AKS-managed KEDA owner to remove.
Apply only in a representative non-production deployment; an offline copy of
production state still points at production resources and is never an apply
target.

### Azure topology and default changes to review

The Azure port is not a state-only refactor. Preserve all legacy variable values
for the first plan where possible, then review these changes independently:

- The minimum AzureRM provider is now 4.81, Helm moves from provider 2.x to 3.x,
  and both roots require Terraform 1.7 or newer. Initialize with the new lock file
  only in the disposable backend first and inspect provider-driven diffs.
- `kubernetes_version` now defaults to Azure's current selection instead of
  `1.30`. When null, the AKS automatic upgrade channel is `stable`; when pinned,
  it is `patch`. Pin and test a supported version rather than unintentionally
  combining an AKS upgrade with the state migration.
- The AKS default and application pool names, VM sizes, and scaling defaults are
  preserved. The default pool gains `worker-type=system` and the application
  pool gains `worker-type=reducto`; the shared chart and KEDA overlay depend on
  these labels. New installs also restrict the default pool to critical
  add-ons. Legacy clusters have no such taint, so set
  `default_node_pool_only_critical_addons = false` for the migration. Turning
  the taint on later rotates the system pool through a temporary pool; do it
  as a separate change and review workload placement, disruption budgets, and
  drain behavior first.
- AKS `dns_prefix` changes from `${var.name}-aks` to the same computed cluster
  name. This is usually the same value, but confirm it in the plan. The
  consolidated default removes the legacy `0.0.0.0/0` API authorization; carry
  the legacy CIDRs explicitly during the first ownership plan if they are still
  required for operator access.
- The on-prem private DNS Terraform addresses move as shown above, while both
  VNet link names and the zone names are preserved. No DNS object replacement
  should occur solely because of the address rename. Verify private name
  resolution after the move.
- Moving the generated PostgreSQL administrator password preserves its existing
  state value. Set `postgres_password_length = 16` for the initial cutover to
  match the legacy configuration and avoid coupling state adoption to a
  credential rotation. Raise it to the new default of 24 later in a separate,
  reviewed plan that coordinates PostgreSQL and the Reducto Helm rollout.
- The PostgreSQL server version is now variable-driven but still defaults to
  16. The infrastructure root creates an Azure `CanNotDelete` management lock
  when `protect_data_resources = true`; stop on any proposed replacement.
- The AKS subnet retains its Cognitive Services service endpoint. The
  PostgreSQL delegation name is preserved.
- The storage account and container names and LRS default are preserved. Azure
  `CanNotDelete` management locks replace the legacy lifecycle-edit teardown.
  The account now explicitly enables public network access and shared-key
  access and disallows nested items from being public; review any in-place
  security changes reported by AzureRM.
- The Computer Vision account and custom subdomain names are preserved. No
  replacement should occur solely because of the port; stop on any proposed
  replacement because it would change the endpoint and key.
- The Reducto release moves to the shared chart pin (currently `1.12.25`) and common/Azure values,
  gains the common authentication switch, timeout behavior, worker node
  selector, expanded nginx timeouts, and explicitly disables ingress TLS for the
  private DNS ingress. Treat the first apply as a chart upgrade and application
  configuration change in addition to its state move; terminate TLS upstream or
  configure private-PKI certificates separately.
- The current chart baseline is `1.12.2`. Its optional new Reducto architecture
  workloads remain disabled by chart defaults. Do not combine state adoption
  with the future chart `1.13` default workload expansion; certify that chart
  and its additional microservices as a separate upgrade after it exists.

The port deliberately preserves cutover-sensitive Azure object names. Do not
accept a plan that replaces the AKS cluster or pools, PostgreSQL server, storage
account/container, DNS objects, Private Link Service, or Computer Vision account
solely because Terraform configuration moved repositories. Investigate any such
replacement before the production cutover.

## Verify the migrated test state

After the moves, save another backup and inspect both address and infrastructure
diffs:

```sh
terraform state pull > "$MIGRATION_DIR/test-after-moves.tfstate"
terraform state list | sort > "$MIGRATION_DIR/test-after-moves.addresses"
terraform validate
terraform plan -refresh-only -out="$MIGRATION_DIR/refresh.tfplan"
terraform show "$MIGRATION_DIR/refresh.tfplan"
terraform apply "$MIGRATION_DIR/refresh.tfplan"
terraform plan -out="$MIGRATION_DIR/cutover.tfplan"
terraform show "$MIGRATION_DIR/cutover.tfplan"
```

Apply the reviewed refresh-only plan before generating the normal saved plan.
Even when it changes no remote objects, applying it can write refreshed state
and increment the state serial. A normal plan generated before that write is
stale and Terraform will correctly reject it. Do not generate both plans first
and then apply the refresh-only plan.

For Azure, perform the refresh/state-list checks independently in both roots
and store artifacts with `azure-infrastructure` and `azure-platform` names. Use
`make azure-plan` for the final paired normal plan only after the infrastructure
handoff outputs exist. In each root, finish any reviewed refresh-only apply
before generating that root's normal saved plan. A clean infrastructure plan
does not compensate for a platform replacement, and vice versa.

Acceptance criteria:

- No existing cloud database, cluster, network, subnet, bucket, service account,
  IAM identity, Helm release, or Kubernetes namespace is planned for replacement
  because of an address change.
- The refresh-only plan contains no unexplained drift.
- Every delete or replacement in the normal plan is understood and explicitly
  approved. A migration plan is not acceptable merely because Terraform can
  apply it.
- Expected creates are limited to newly enabled features and objects that did
  not exist in the legacy configuration.
- Helm upgrades, Kubernetes version changes, node-pool changes, and database
  changes are reviewed independently from state moves.

Use `terraform state show ADDRESS` before and after each uncertain mapping to
compare the remote object ID and immutable identity fields. For module-internal
surprises, compare the two sorted address files and map only objects whose cloud
IDs are identical. Import an existing object only when no source state address
exists; use the owning provider's documented import ID and test the import in the
disposable backend.

## Production cutover and rollback

Repeat the tested procedure against production using the exact commands and
variable set accepted in the disposable backend:

1. Freeze Terraform automation and obtain exclusive backend access.
2. Pull and securely store a fresh production state backup.
3. Initialize the applicable new root against the unchanged production backend
   and select the same workspace. For Azure, execute the rehearsed partition
   into two new backends rather than pointing both roots at the combined state.
4. Execute only the tested address moves and imports.
5. Run refresh-only and normal saved plans. Stop on any unreviewed replacement.
6. Apply the reviewed saved plan, then verify application health, workers,
   ingress, DNS/TLS, database connectivity, object storage, autoscaling, and
   monitoring.
7. Record the repository revision, plan artifact, state serial, and operator.

If failure occurs before an apply, stop all Terraform writers and restore the
backed-up state through the backend's supported, locked recovery procedure; then
return to the exact legacy revision and variables. Do not copy a state file over
a newer state while another writer is active. If an apply already changed live
infrastructure, restoring state alone does not roll back those changes—reconcile
the live resources first and use a reviewed Terraform plan to recover.

Do not archive the legacy repositories until at least one representative AWS,
GCP, and Azure deployment has completed this procedure and a subsequent
no-change plan has been recorded.
