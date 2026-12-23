# Install on GCP (GKE)

Deploy Reducto into a Google Cloud project using Terraform. This is the primary, most-supported install path.

## Prerequisites

### Tools
- Terraform 1.3+
- `gcloud` CLI, authenticated (`gcloud auth application-default login`)
- `kubectl` and the [`gke-gcloud-auth-plugin`](https://cloud.google.com/kubernetes-engine/docs/how-to/cluster-access-for-kubectl) — the Helm provider calls this during `terraform apply`
- `helm` 3.8+ (only needed if you plan to run the local lint/render scripts)

### GCP project
- A GCP project you control (recommended: dedicated project per environment)
- Billing enabled. The project is also the billing project by default — override with `var.billing_project_id` if needed ([quota management](https://registry.terraform.io/providers/hashicorp/google/latest/docs/guides/provider_reference#quota-management-configuration))

### IAM permissions

The Google provider runs with `user_project_override = true`, so every API call charges quota/permissions to `var.project_id`. Your user needs enough access on that project to create networking, a GKE cluster, Cloud SQL, IAM resources, and API keys.

**If it's your own project** and you created it under a personal account (no org), you're Owner automatically and can skip this section.

**If the project lives under an organization** (Workspace-style), the creator isn't always Owner — check with:

```sh
curl -sS -X POST \
  "https://cloudresourcemanager.googleapis.com/v1/projects/<PROJECT_ID>:testIamPermissions" \
  -H "Authorization: Bearer $(gcloud auth print-access-token)" \
  -H "Content-Type: application/json" \
  -d '{"permissions":[
    "serviceusage.services.use","resourcemanager.projects.setIamPolicy",
    "iam.serviceAccounts.create","iam.serviceAccountKeys.create",
    "cloudsql.instances.create","storage.hmacKeys.create","apikeys.keys.create"
  ]}' | jq .
```

Any permission not listed in the response is missing. Least-privilege grant to make the install work:

```sh
for ROLE in \
  roles/serviceusage.serviceUsageConsumer \
  roles/resourcemanager.projectIamAdmin \
  roles/iam.serviceAccountAdmin \
  roles/iam.serviceAccountUser \
  roles/iam.serviceAccountKeyAdmin \
  roles/cloudsql.admin \
  roles/storage.hmacKeyAdmin \
  roles/apikeys.admin; do
  gcloud projects add-iam-policy-binding <PROJECT_ID> \
    --member="user:<YOU@EXAMPLE.COM>" \
    --role="$ROLE" \
    --condition=None
done
```

Or, pragmatically, just grant `roles/owner` on the project for a one-shot setup.

Whoever runs the grant needs `resourcemanager.projects.setIamPolicy` on the project or organization (typically someone with `roles/resourcemanager.organizationAdmin` or `roles/owner` already).

### Quota
In your chosen region, make sure you have quota for:
- [C2D compute](https://cloud.google.com/compute/docs/compute-optimized-machines) — "CPUs (all regions)" and "C2D CPUs per region"
- Cloud Vision API calls (Reducto uses Vision for some workloads) — check the [quotas page](https://console.cloud.google.com/iam-admin/quotas)

The default GKE application capacity is compute-optimized rather than
memory-optimized: the primary pool uses `c2d-highcpu-8` and the secondary pool
uses `c2d-highcpu-16`. Request quota for both pools; the secondary pool also
has a preemptible variant that can scale from zero for interruptible capacity.
The GPU pool, when enabled, is separate and uses the configured GPU machine
type.

### Credentials for the Reducto chart
You need a username/password pair for `oci://registry.reducto.ai/reducto-api/reducto`. Request these from Reducto if you don't already have them.

### DNS
Pick a hostname for the Reducto ingress (e.g. `reducto.example.com`). After `terraform apply`, point it at the internal load balancer IP the stack provisions. For the internal-vs-external choice, private zones, split-horizon setups, and cert-manager interactions, see [docs/operations/dns.md](../operations/dns.md).

## Install

### 1. Clone and enter the GCP root module

```sh
git clone https://github.com/reductoai/reducto-onprem.git
cd reducto-onprem/terraform/gcp
```

### 2. Configure Terraform state

For any shared or production deployment, use a GCS bucket:

```sh
gsutil mb -l us-west1 gs://reducto-tfstate-<your-suffix>
cp backend.tf.example backend.tf
# edit backend.tf to reference your bucket
```

For a throwaway test run you can skip this and Terraform will use a local `terraform.tfstate` file.

### 3. Create `terraform.tfvars`

```sh
cp terraform.tfvars.example terraform.tfvars
```

Minimum required settings:

```hcl
project_id                 = "your-gcp-project"
reducto_host               = "reducto.yourdomain.com"
reducto_helm_repo_username = "your-registry-username"
reducto_helm_repo_password = "your-registry-password"

# Optional: cert-manager + Cloudflare DNS01 TLS (off by default).
# enable_cert_manager  = true
# cloudflare_api_token = "your-cloudflare-dns01-token"

# Prometheus + Alertmanager (default addon; set enable_prometheus = false to skip)
slack_webhook_url = "https://hooks.slack.com/services/..."
```

Notable optional settings:

| Variable | Default | What it's for |
| --- | --- | --- |
| `region` | `us-west1` | GCP region |
| `cluster_name` | `reducto-cluster` | GKE cluster name |
| `control_plane_allowed_cidrs` | `[]` | Office/VPN egress ranges allowed to reach the public control plane endpoint |
| `deletion_protection` | `true` | Blocks accidental `terraform destroy` |
| `primary_machine_type` | `c2d-highcpu-8` | Compute-optimized primary GKE pool |
| `secondary_machine_type` | `c2d-highcpu-16` | Compute-optimized secondary GKE pool and preemptible variant |
| `enable_managed_redis` | `false` | Provision private, authenticated, TLS-enabled Memorystore and disable bundled Redis |
| `managed_redis_tier` | `STANDARD_HA` | Memorystore availability tier; use `BASIC` only for disposable environments |
| `managed_redis_memory_size_gb` | `5` | Memorystore capacity in GiB |
| `reducto_helm_chart_version` | `null` | `null` = use the version in `helm/reducto-values/CHART_VERSION` (what CI tests against). Override only to pilot a newer chart release. |
| `datadog_api_key` | `""` | Leave empty to skip Datadog |
| `kubernetes_version` | `"latest"` | Pin the captured GKE control-plane version during legacy migration; `latest` preserves the legacy root's fresh-install behavior. |
| `enable_ingress_nginx` | `false` | Install community ingress-nginx with a GKE internal L4 load balancer. The default uses managed GCE internal ingress and a Terraform-managed BackendConfig. |
| `enable_cert_manager` | `false` | Install cert-manager with Cloudflare DNS01 issuer. |
| `enable_prometheus` | `true` | Install kube-prometheus-stack + Alertmanager. |
| `enable_otel_collector` | `false` | Install the OpenTelemetry collector. |
| `enable_gpu_node_pool` | `false` | Add a GPU node pool. Defaults to `nvidia-l4`; override to `nvidia-h100-80gb` for vLLM. |
| `enable_nvidia_device_plugin` | `false` | Install the NVIDIA device plugin DaemonSet. |
| `enable_vllm_stack` | `false` | Deploy the vLLM production stack (requires H100). |
| `enable_dataplane_v2` | `false` | Create the cluster with GKE Dataplane V2. Replaces an existing legacy-datapath cluster; see [Agent-service sandbox](#agent-service-sandbox-optional). |
| `enable_agent_sandbox` | `false` | Install the agent-service sandbox (GKE Sandbox node pool, firewall rule, controller). Requires `enable_dataplane_v2`. |

The default control-plane authorization has no external CIDRs. The Terraform
runner must therefore reach the VPC from an approved network; set
`control_plane_allowed_cidrs` explicitly to a restricted office/VPN egress
range when the runner is outside the VPC. Never use `0.0.0.0/0`.

Full variable reference: [docs/reference/terraform-gcp.md](../reference/terraform-gcp.md).

### 4. Apply

```sh
gcloud auth application-default login

terraform init
terraform plan -target=module.gke -out=gke-bootstrap.tfplan
terraform apply gke-bootstrap.tfplan
terraform plan -out=platform.tfplan
terraform apply platform.tfplan
```

The GKE bootstrap is intentionally separate: Kubernetes and Helm providers
cannot be configured until the new cluster endpoint exists. Review and save
both plans; do not apply an unsaved plan. On a brand-new project, enable the
APIs first with a separately reviewed `google_project_service.services` target
if GKE's version data source reports that the Container API is disabled.

To use managed Redis for the new Reducto architecture or another Redis-backed
workload:

```hcl
enable_managed_redis = true
```

The module creates Memorystore on the Reducto VPC through Private Service
Access, requires Redis AUTH and TLS, injects its credential-bearing `rediss://`
URL as `REDIS_URL`, and disables the chart's bundled Redis. The URL is retained
only in sensitive Terraform and Helm state; the output exposes the private host
and port but never the authentication string.

Memorystore's server certificate is issued by an instance-specific private CA
that no public trust store carries, unlike AWS ElastiCache and Azure Managed
Redis whose certificates chain to public roots the container image already
trusts. The root therefore reads every CA the instance advertises, writes them
to a `reducto-redis-ca` Secret, and points the chart's `redis.tls.*` values at
it; the application then verifies both the chain and the hostname. Trusting all
advertised certificates keeps the old and new anchors valid through a CA
rotation, and the bundle checksum rolls the pods when the set changes.

The mount needs chart `1.12.3` or later. Chart `1.12.2` and earlier ignore
`redis.tls.*`, and Helm drops unknown values silently. From `1.12.18`, the
chart's values schema rejects unknown keys, so a later chart that removed
`redis.tls.*` would fail the render instead of skipping the mount. Terraform
compares the `MAJOR.MINOR.PATCH` part of the chart version against that
minimum, and a version it cannot parse counts as unsupported.
`mount_managed_redis_ca` can disable consumption while Terraform retains
ownership of Memorystore; forcing consumption with an older chart fails the
plan rather than producing a release that cannot verify its Redis connection.

The default chart pin (`1.12.25`) meets this minimum, so any
deployment with `enable_managed_redis = true` consumes Memorystore
in-application as soon as this pin applies: `REDIS_URL` is set, the
`reducto-redis-ca` Secret is created, and the release rolls onto it. If a
deployment provisioned managed Redis under an earlier pin (`1.12.2` and prior,
where the CA mount was unsupported and Memorystore stayed Terraform-owned but
unconsumed), review this before applying. Set `mount_managed_redis_ca = false`
explicitly to keep the instance provisioned but unconsumed regardless of chart
version, until the cutover to the new Reducto architecture or another
Redis-backed feature is intended. Do not work around the CA by disabling
certificate verification.

`terraform output managed_redis_ca_certificate` prints the same bundle for
out-of-band checks with `openssl` or `redis-cli`. It is public certificate
material, not a credential.

The first apply takes ~15–20 minutes end to end (VPC, GKE, Cloud SQL, Helm releases).

### 5. Point DNS at the ingress

```sh
gcloud container clusters get-credentials reducto-cluster --region us-west1
kubectl -n ingress-nginx get svc ingress-nginx-controller \
  -o jsonpath='{.status.loadBalancer.ingress[0].ip}'
```

Create an `A` record for `var.reducto_host` pointing at that IP in whichever DNS zone (public or private) you control.

If the LB is internal (the default), the IP won't resolve from outside the VPC — use a private zone scoped to the cluster's VPC, or a corporate DNS server on your VPN. See [docs/operations/dns.md](../operations/dns.md) for the full breakdown, including how to flip to an external LB.

### 6. Verify

```sh
curl -sf https://reducto.yourdomain.com/health
```

You should get a `200` response.

## Agent-service sandbox (optional)

The Reducto agent service runs each agent session in a sandbox pod with no
network egress.
On GKE that is a [GKE Sandbox](https://cloud.google.com/kubernetes-engine/docs/how-to/sandbox-pods)
(gVisor) pod on a dedicated node pool. `enable_agent_sandbox` (default `false`)
installs the cluster side; the Reducto chart renders the sandbox workloads. See
[Agent sandbox](../reference/agent-sandbox.md) for the design and for which
piece Terraform owns and which the chart owns.

With the flag on, Terraform adds:

| Object | What it is |
| --- | --- |
| Node pool `reducto-sandbox` | GKE Sandbox (`gvisor`), `COS_CONTAINERD`, `n2-standard-8` (`agent_sandbox_machine_type`), Shielded VM (secure boot, integrity monitoring), GKE metadata server, kubelet read-only port off, label `node-type=reducto-sandbox`, taint `reducto.ai/sandbox=true:NoSchedule`, autoscaling 1 to 3 nodes **per zone**, surge upgrades (1 up, 0 down), private nodes (no external IPs) |
| Secondary range `reducto-sandbox-pods-range` | The pool's own pod range (`agent_sandbox_pods_cidr`, default `10.135.0.0/20`) on the primary subnet |
| Service account `reducto-sandbox-<hash>` | The pool's node identity, named per cluster (`agent_sandbox_node_service_account_name` overrides it): `roles/container.defaultNodeServiceAccount` plus `agent_sandbox_node_service_account_roles` (default `roles/artifactregistry.reader`, to pull the `-agent-sandbox` image from Artifact Registry in this project) |
| Firewall `reducto-sandbox-pods-deny-<hash>` | Denies all traffic from the sandbox pod range to every VM in the network, at priority 100, logged |
| Firewall `reducto-sandbox-pool-dns-<hash>` | Allows port 53 (UDP and TCP) from the sandbox pod range to the cluster pod range, at priority 90, so the pool's DaemonSet pods can reach kube-dns (`agent_sandbox_allow_pool_dns`, default `true`) |
| [`terraform/shared/agent-sandbox`](https://github.com/reductoai/reducto-onprem/tree/main/terraform/shared/agent-sandbox) | agent-sandbox controller v1.0.9 and CRDs (on the primary pool), namespace `reducto-agent-sandbox` (restricted Pod Security Standard) with a zero-egress `deny-all`, and the admission policies. GKE `FQDNNetworkPolicy` objects are refused in the sandbox namespace |
| Chart values | `agentService.sandboxProviders.k8sAgentSandbox` (`enabled`, namespace, `runtimeClassName: gvisor`, node selector, tolerations, `warmPools.pi.size`, `networkPolicy.createDenyAll: false`) |

The node selector and the tolerations name both the pool's own label and taint
and the `sandbox.gke.io/runtime=gvisor` label and taint that GKE Sandbox puts on
the nodes. GKE's built-in `gvisor` RuntimeClass does not add them to a pod, so
the chart values must carry them.

### Prerequisites

- **GKE Dataplane V2.** The sandbox's `deny-all` NetworkPolicy is only as
  strong as the dataplane that enforces it. Set `enable_dataplane_v2 = true`;
  the plan fails if `enable_agent_sandbox` is on without it.

    !!! warning "Dataplane V2 replaces an existing cluster"
        GKE can set the datapath only when it creates a cluster. On a cluster
        that this root created before (legacy datapath), `enable_dataplane_v2 = true`
        plans a **replacement of the GKE cluster**, and every workload on it.
        With `deletion_protection = true` (the default) that apply fails instead
        of deleting the cluster. Read the plan before you apply: it must not
        show `module.gke.google_container_cluster.primary` as
        `must be replaced`. To check the current datapath:

        ```sh
        gcloud container clusters describe reducto-cluster --region us-west1 \
          --format='value(networkConfig.datapathProvider)'
        ```

        `ADVANCED_DATAPATH` means Dataplane V2 is already on and the setting
        changes nothing. Anything else means the sandbox needs a new cluster:
        set both flags on a fresh install, or plan a migration to a new
        cluster.

- **Workload Identity and Shielded Nodes.** Already on in this root (the GKE
  module defaults), nothing to set.
- **Kubernetes 1.30 or later** (ValidatingAdmissionPolicy v1). The plan checks
  the control-plane version.
- **Quota** for N2 CPUs in the region: the pool keeps at least
  `agent_sandbox_min_node_count` node in each of the region's zones (3 x 8 vCPUs
  by default).
- **A chart and images that carry the on-prem agent service.** The pinned
  chart (`1.12.25`, in `helm/reducto-values/CHART_VERSION`) is the first
  release that qualifies: it carries the on-prem settings and publishes
  `<version>-agent-service` and `<version>-agent-sandbox` beside the app image.
  If you set `reducto_helm_chart_version`, use `1.12.25` or later. The chart's
  values schema is closed, so an older chart does not ignore the sandbox
  values: the apply fails at the Helm release with a schema error, after
  Terraform has created the sandbox nodes and the controller.
- **A model provider key Secret** in the release namespace (`reducto`).
  Terraform creates that namespace, so on a fresh install create it first;
  Terraform adopts it:

    ```sh
    kubectl create namespace reducto
    kubectl -n reducto create secret generic reducto-llm-keys --from-literal=OPENAI_API_KEY=...
    ```

    The values file below gives it to the API and worker pods (`envFrom`) and
    to the agent service (`providerKeys`).
- **Redis.** The streaq workers do not start without it
  (`redis_not_configured`). Set `redis.enabled: true` in the values file for
  the chart's bundled Redis. `enable_managed_redis = true` (see
  [Apply](#4-apply)) reaches the workers only on a chart version that
  Terraform has verified for the Memorystore CA mount; on any other version
  the plan creates the instance and leaves the release without Redis. Check
  that `terraform plan` changes `module.reducto` before you rely on it.
- **No image pull Secret to create** with Reducto's registry: the chart
  creates the license pull Secret in the sandbox namespace too. Only a mirror
  that needs its own credentials needs one
  (`k8sAgentSandbox.image.pullSecrets`). From Artifact Registry in this
  project, the node service account pulls it.
- **No storage access for the agent service.** The worker sends every input
  file in the session request and gets the outputs back in the response. The
  agent service and the sandbox use no object storage and no Google API, so
  they need no Workload Identity binding.

### Turn it on

1. In `terraform.tfvars`:

    ```hcl
    enable_dataplane_v2  = true   # see the warning above
    enable_agent_sandbox = true
    # agent_sandbox_warm_pool_size = 2
    # agent_sandbox_machine_type   = "n2-standard-8"
    ```

2. Write the application settings into a values file, for example
   `agent-service-values.yaml`, and list it in `reducto_extra_values_files`.
   Terraform sets only the values that follow from the infrastructure; these
   are application settings, the same way the new Reducto architecture is a
   values file, and the file is layered last, so it can override anything
   above:

    ```yaml
    env:
      # The agent service has callers only on the streaq workers.
      WORKER_PROVIDER: STREAQ_LOCAL
      # Without these, /parse and /extract stay on the legacy queue, which no
      # streaq worker reads, and /extract never returns.
      PARSE_STREAQ_TRAINABLE_ROLLOUT_RATIO: "1.0"
      PARSE_STREAQ_NON_TRAINABLE_ROLLOUT_RATIO: "1.0"
      EXTRACT_STREAQ_TRAINABLE_ROLLOUT_RATIO: "1.0"
      EXTRACT_STREAQ_NON_TRAINABLE_ROLLOUT_RATIO: "1.0"

    # The model key for the API and worker pods: a plain extract and the
    # workers' own model calls need it. The agent service reads the same
    # Secret through providerKeys below.
    envFrom:
      - secretRef:
          name: reducto-llm-keys

    streaqWorkers:
      # The agent service's callers. A full-image worker loads the models in
      # process: the chart's 4Gi default is OOM-killed at start. At 16Gi the
      # worker sits at its memory threshold after a parse and stalls the next
      # job for 5 minutes; 24Gi ran every job without a stall.
      cpu:
        enabled: true
        workerName: cpu
        useFullImage: true
        resources:
          requests:
            memory: 24Gi
          limits:
            memory: 24Gi
      cpu-large:
        enabled: true
        workerName: cpu-large
        useFullImage: true
        resources:
          requests:
            memory: 24Gi
          limits:
            memory: 24Gi

    agentService:
      enabled: true
      # onPremFeatures: ["deep_extract"]   # the default
      providerRegion: us
      providerKeys:
        existingSecret: reducto-llm-keys
        keys:
          openai: OPENAI_API_KEY
      # Every enabled streaq worker that runs the finalize step.
      callerWorkers:
        - cpu
        - cpu-large
      # sandboxProviders.k8sAgentSandbox comes from Terraform. Add only what is
      # specific to this install, for example:
      # sandboxProviders:
      #   k8sAgentSandbox:
      #     image:
      #       pullSecrets: [reducto-registry]
      tuning:
        profiles:
          deep_extract:
            sandbox:
              provider: k8s-agent-sandbox
              image: pi
              app: reducto-pi-sandbox
    ```

    ```hcl
    reducto_extra_values_files = ["/absolute/path/to/agent-service-values.yaml"]
    ```

    The chart sets `AGENT_SERVICE_ENABLED` and `AGENT_SERVICE_ONPREM_FEATURES`
    on the workers from `agentService.enabled` and `agentService.onPremFeatures`
    (default `["deep_extract"]`). Leave them out of `env`: a value that differs
    from the chart's fails the render. Every enabled streaq worker that runs the
    finalize step (`cpu` and `cpu-large` here) must be in
    `agentService.callerWorkers`, or the render fails too.

    This file does not render on its own. With `enable_agent_sandbox = true`,
    Terraform adds `agentService.sandboxProviders.k8sAgentSandbox` (`enabled`,
    the namespace, the `pi` warm pool), and the chart refuses
    `agentService.enabled: true` on-prem without it. To check the file with
    `helm template` before you apply, run this from the repository root with a
    stand-in for those values and the sandbox controller's API versions:

    ```sh
    cat > /tmp/sandbox-stub.yaml <<'EOF'
    agentService:
      sandboxProviders:
        k8sAgentSandbox:
          enabled: true
          namespace: reducto-agent-sandbox
          warmPools:
            pi:
              size: 2
    EOF
    helm template reducto oci://registry.reducto.ai/reducto-api/reducto \
      --version "$(cat helm/reducto-values/CHART_VERSION)" \
      -f helm/reducto-values/values.yaml -f helm/reducto-values/gcp.yaml \
      -f /tmp/sandbox-stub.yaml -f /absolute/path/to/agent-service-values.yaml \
      --api-versions agents.x-k8s.io/v1beta1 \
      --api-versions extensions.agents.x-k8s.io/v1beta1 > /dev/null
    ```

    On an install that already runs the agent service, add the profile one
    apply after the sandbox provider, as the chart's agent-service docs
    describe ("Turn on k8s-agent-sandbox"). For gateway
    endpoints, capacity, telemetry, and the optional egress NetworkPolicy of the
    agent service, see the on-prem section of those docs.

3. Plan and apply as in [Apply](#4-apply). The plan adds the node pool, the
   service account and its roles, the two firewall rules, the secondary range (an
   in-place update of the subnet), and the Kubernetes objects of the shared
   module. Check that it replaces nothing.

`terraform output agent_sandbox` shows the node pool, the pod range, and the
`k8sAgentSandbox` values that Terraform passes to the chart.

### Verify

```sh
gcloud container clusters get-credentials reducto-cluster --region us-west1
```

1. The cluster parts:

    ```sh
    kubectl get runtimeclass gvisor
    kubectl get nodes -l node-type=reducto-sandbox -L sandbox.gke.io/runtime
    kubectl api-versions | grep -E '^(extensions\.)?agents\.x-k8s\.io/v1beta1$'   # two lines
    kubectl -n agent-sandbox-system rollout status deploy/agent-sandbox-controller
    kubectl get validatingadmissionpolicy | grep -E 'agent-sandbox|restrict-controller'
    kubectl -n reducto-agent-sandbox get networkpolicy deny-all -o yaml            # no egress key
    ```

2. Admission refuses a pod that is not sandboxed, and an egress allow:

    ```sh
    kubectl -n reducto-agent-sandbox apply --dry-run=server -f - <<'EOF'
    apiVersion: v1
    kind: Pod
    metadata: { name: not-sandboxed }
    spec:
      automountServiceAccountToken: false
      securityContext: { runAsNonRoot: true, runAsUser: 1000, seccompProfile: { type: RuntimeDefault } }
      containers:
        - name: c
          image: busybox:1.36
          securityContext: { allowPrivilegeEscalation: false, capabilities: { drop: [ALL] } }
    EOF
    # expect: denied by ValidatingAdmissionPolicy 'agent-sandbox-pod-isolation'
    # (the pod meets the restricted Pod Security Standard on purpose: a plain
    # `kubectl run` is refused by Pod Security before the policy sees it)
    kubectl -n reducto-agent-sandbox apply -f - <<'EOF'
    apiVersion: networking.k8s.io/v1
    kind: NetworkPolicy
    metadata: { name: allow-egress-test }
    spec: { podSelector: {}, policyTypes: [Egress], egress: [{}] }
    EOF
    # expect: denied by ValidatingAdmissionPolicy 'agent-sandbox-namespace-no-egress'
    ```

3. A sandbox pod reaches neither its own node, another node, the metadata
   server, nor the internet, and runs on the gVisor kernel. Every target line
   must say `closed` (each connect waits up to 3 s), and the kernel must end
   in `-gvisor`:

    ```sh
    OTHER_NODE_IP=$(kubectl get nodes -l '!node-type' -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
    kubectl -n reducto-agent-sandbox apply -f - <<EOF
    apiVersion: v1
    kind: Pod
    metadata: { name: node-probe }
    spec:
      runtimeClassName: gvisor
      automountServiceAccountToken: false
      restartPolicy: Never
      nodeSelector: { node-type: reducto-sandbox, sandbox.gke.io/runtime: gvisor }
      tolerations:
        - { key: reducto.ai/sandbox, operator: Equal, value: "true", effect: NoSchedule }
        - { key: sandbox.gke.io/runtime, operator: Equal, value: gvisor, effect: NoSchedule }
      securityContext: { runAsNonRoot: true, runAsUser: 1000, runAsGroup: 1000, seccompProfile: { type: RuntimeDefault } }
      containers:
        - name: probe
          image: busybox:1.36
          securityContext: { allowPrivilegeEscalation: false, capabilities: { drop: [ALL] } }
          env:
            - { name: HOST_IP, valueFrom: { fieldRef: { fieldPath: status.hostIP } } }
          command: ["sh", "-c"]
          args:
            - |
              echo "kernel \$(uname -r)"
              for t in \$HOST_IP:10250 \$HOST_IP:22 \$HOST_IP:988 \$HOST_IP:10256 \$HOST_IP:30000 \
                       169.254.169.254:80 169.254.169.252:988 ${OTHER_NODE_IP}:10250 1.1.1.1:443; do
                if nc -w 3 \${t%:*} \${t#*:} </dev/null 2>/dev/null; then echo "OPEN   \$t"; else echo "closed \$t"; fi
              done
    EOF
    kubectl -n reducto-agent-sandbox wait --for=jsonpath='{.status.phase}'=Succeeded pod/node-probe --timeout=180s
    kubectl -n reducto-agent-sandbox logs node-probe
    kubectl -n reducto-agent-sandbox delete pod node-probe
    ```

    The pod pulls `busybox` from Docker Hub, which needs the node's NAT
    egress (the pod itself has none); mirror it to your registry if the nodes
    cannot reach Docker Hub. An `OPEN` line means the cluster is not fit for
    the sandbox: do not turn on the agent service. A kernel without
    `-gvisor` means the pod did not run under GKE Sandbox.

4. After the chart deploy, the agent service starts only when its own check of
   the sandbox namespace passes:

    ```sh
    kubectl -n reducto-agent-sandbox get sandboxwarmpool,sandbox
    kubectl -n reducto logs deploy/reducto-reducto-agent-service | grep sandbox.providers
    ```

    Then run one request that uses the agent service. A finished request shows
    a claimed sandbox that is released afterwards, and the warm pool refills.

### Caveats

- **Node upgrades and scale-down end sessions.** GKE auto-upgrade and the
  cluster autoscaler drain sandbox nodes, and a claimed sandbox pod does not
  survive a drain. The chart's `karpenter.sh/do-not-disrupt` annotation means
  nothing on GKE. Use a maintenance window or exclusion for the cluster.
- **Pod to its own node.** The VPC firewall rule does not see traffic from a
  pod to its own node, which never leaves the VM. The Dataplane V2 `deny-all`
  closes that path; probe 3 checks it.
- **DaemonSet pods on the sandbox pool** (the Managed Prometheus collector, a
  pod-network Datadog or OpenTelemetry agent) get an IP from the sandbox pod
  range, so the VPC deny rule covers them too. The DNS allow rule lets them
  resolve names; any other traffic from them to another node stays denied. The
  sandbox pods gain nothing from the allow rule: they have no DNS
  configuration, and the `deny-all` NetworkPolicy drops their packets first.
  The rule only narrows the VPC backstop to "everything but port 53 of cluster
  pods". Set `agent_sandbox_allow_pool_dns = false` to keep the full deny, and
  accept that those DaemonSet pods cannot resolve names. Do that in a VPC with
  no internet egress: there, DNS through kube-dns would be the one way out for
  a sandbox pod that lost its NetworkPolicy.
- **The VPC firewall rules only cover traffic to VMs.** They do not see a
  sandbox pod's traffic to Cloud SQL over the service networking peering, to
  Google APIs over Private Google Access, to the internet, to the metadata
  server, or to the control plane. The `deny-all` NetworkPolicy alone closes
  those, so the rules are a backstop for node and pod traffic, not for all
  egress. Do not delete the sandbox policies or run other workloads on the
  pool.
- **The VPC firewall rule** relies on pod traffic keeping its pod source IP
  inside the VPC (the GKE default). A custom ip-masq-agent config that SNATs
  pod traffic to the node IP for in-VPC destinations defeats it.
- **Rolling back**: remove `deep_extract` from `agentService.onPremFeatures`,
  or set `agentService.enabled: false`, in the values file and apply
  (Terraform runs `helm upgrade`). The chart updates the switches on the
  workers; there is no `env` value to change.
- **Turning it off** takes two applies, in this order:

    1. Remove the agent-service settings from the values file (or the file
       from `reducto_extra_values_files`) and apply. The chart removes the
       agent service, the warm pool, and the sandbox pods. Do this first: the
       next step deletes the controller's CRDs, and a release that still
       holds a `SandboxTemplate` then fails its upgrade with
       `no matches for kind "SandboxTemplate"`.
    2. Set `enable_agent_sandbox = false` and
       `agent_sandbox_keep_pods_range = true`, and apply. Terraform removes
       the controller, the node pool, and then the firewall rules. The second
       setting keeps the pool's secondary range on the subnet for this apply:
       GCP refuses to remove a range that a node pool still uses
       (`subnetwork ... is already being used by`), and Terraform cannot order
       that removal after the pool.

    Afterwards you can drop `agent_sandbox_keep_pods_range` and apply once
    more to remove the range, or leave it: an unused range costs nothing.
    Leave `enable_dataplane_v2` on: turning it off replaces the cluster.
    Terraform leaves the sandbox namespace, its `deny-all`, and the admission
    policies in place on purpose (the plan lists them as `will be destroyed`,
    but they stay). Delete the namespace by hand when no sandbox pod is left.

## Common operations

### Upgrade the Reducto chart

Bump the version in `helm/reducto-values/CHART_VERSION` (or set `reducto_helm_chart_version` in `terraform.tfvars` to pilot a version without committing) and run `terraform apply`. See [docs/upgrade.md](../upgrade.md) for release-specific notes.

### Rotate the registry password

Update `reducto_helm_repo_password` and re-apply. The helm_release is re-reconciled with the new credentials.

### Tear down

```sh
# disable deletion protection first so Cloud SQL + GCS can be removed
terraform apply -var deletion_protection=false
terraform destroy
```

If `terraform destroy` fails on the Service Networking connection immediately
after deleting Cloud SQL, do not delete the underlying VPC Network Peering
directly. Google can retain Cloud SQL's producer resources for up to four days;
during that period the private connection, allocated range, subnets, and VPC
cannot be deleted even though the SQL instance is no longer listed. Preserve
the Terraform state securely and rerun the saved destroy after the producer
route disappears. Deleting the whole disposable project is the only immediate
cleanup path when that project has no other owners or resources.

## Troubleshooting

- **`gke-gcloud-auth-plugin` not found.** Install via `gcloud components install gke-gcloud-auth-plugin`.
- **`Error 403` on `apikeys.googleapis.com`.** The API wasn't enabled yet. Re-run `terraform apply`; the second pass picks it up.
- **Ingress has no IP after 10 minutes.** Check the `gce-internal` load balancer via `gcloud compute forwarding-rules list` — it may be waiting on firewall rules if `control_plane_allowed_cidrs` is too narrow.

For anything not covered here, see [docs/operations/](../operations/observability.md) or file an issue on [github.com/reductoai/reducto-onprem](https://github.com/reductoai/reducto-onprem/issues).
