# Install on Azure

Azure is intentionally split into two Terraform roots:

1. `terraform/azure-infrastructure` creates the resource group, network, AKS,
   PostgreSQL Flexible Server, Blob Storage, Computer Vision, private DNS, and
   role assignments.
2. `terraform/azure-platform` connects to the completed AKS cluster and installs
   internal ingress, KEDA, Prometheus, optional Datadog, Reducto, and optional
   Private Link.

The split makes a fresh deployment deterministic. Kubernetes, kubectl, and Helm
providers are not configured until the AKS API exists. The repository wrapper
runs both stages end to end and passes infrastructure outputs to the platform
through a temporary mode-`0600` file that is removed on exit.

This page describes a **fresh deployment**. An existing deployment created by
`reducto-onprem-azure` has combined infrastructure and platform state; follow
the [legacy migration runbook](../migrate-from-legacy.md#azure-split-state-migration)
instead of applying these roots to it as if it were new.

## Prerequisites

- Terraform 1.3 or newer, Azure CLI, `jq`, and `kubectl`
- An Azure subscription with quota for the selected AKS VM sizes
- Permission to create resource groups, networking, AKS, PostgreSQL, Storage,
  role assignments, Private DNS, Private Link, and Cognitive Services
- Reducto OCI registry credentials
- A public egress CIDR for each operator or CI runner that administers AKS
- Acceptance of the Azure AI service terms when required by the subscription

Authenticate and select the subscription:

```sh
az login
az account set --subscription YOUR_SUBSCRIPTION_ID
az account show --output table
```

## Configure a fresh deployment

Keep variables outside the repository or in ignored `*.tfvars` files. For a
disposable development environment, create an infrastructure file such as
`/tmp/reducto-azure-infrastructure.tfvars`:

```hcl
name                = "reductodemo"
subscription_id     = "00000000-0000-0000-0000-000000000000"
resource_group_name = "reducto-demo"
location            = "westus3"

private_dns_zone_name = "reducto.example.com"
reducto_api_subdomain = "api"

cluster_endpoint_public_access_cidrs = ["203.0.113.10/32"]

postgres_high_availability_mode  = ""
reducto_node_pool_min_count       = 2
reducto_node_pool_vm_size         = "Standard_F16s_v2" # compute-optimized application nodes
storage_account_replication_type = "LRS"
protect_data_resources           = false

# Opt in when the new Reducto architecture or another Redis-backed feature is enabled.
enable_managed_redis = true

# Opt in for the on-prem agent service; see "Agent-service sandbox" below.
# Set enable_cilium_dataplane on fresh installs that may run the agent service.
# enable_cilium_dataplane = true
# enable_agent_sandbox    = true
```

Use a unique `name`, resource group, DNS zone, and non-overlapping address space
when another Reducto environment exists in the subscription. Keep
`protect_data_resources = true` for persistent environments.

Create a restricted platform file such as
`/tmp/reducto-azure-platform.tfvars`:

```hcl
reducto_helm_repo_username = "..."
reducto_helm_repo_password = "..."

# Keep true to exercise the full private connectivity path.
enable_private_link_service = true

# Prometheus + Alertmanager are enabled by default. Set false only when an
# equivalent customer-managed monitoring stack is authoritative.
# enable_prometheus = false
# slack_webhook_url = "https://hooks.slack.com/services/..."

# On-prem agent service; see "Agent-service sandbox" below.
# enable_agent_sandbox = true
```

Protect both files, especially the platform file:

```sh
chmod 600 /tmp/reducto-azure-infrastructure.tfvars
chmod 600 /tmp/reducto-azure-platform.tfvars

export AZURE_INFRA_VAR_FILE=/tmp/reducto-azure-infrastructure.tfvars
export AZURE_PLATFORM_VAR_FILE=/tmp/reducto-azure-platform.tfvars
```

### Node sizing

The AKS system pool and Reducto application pool have different purposes. The
system pool uses a small general-purpose D-series VM and is restricted to
critical cluster add-ons. The Reducto pool defaults to the compute-optimized
`Standard_F16s_v2` family, with autoscaling from 4 to 50 nodes. Keep the
compute-optimized pool for Reducto workers; change
`reducto_node_pool_vm_size` only when you have a measured workload-specific
reason and matching regional quota. GPU workloads use a separate pool when
enabled.

The platform file is optional when its required values are supplied through
`TF_VAR_*`, for example `TF_VAR_reducto_helm_repo_username` and
`TF_VAR_reducto_helm_repo_password`. Do not put secrets in shell history.

## State backends

Infrastructure and platform are separate state boundaries. Production must use
two distinct encrypted and locked backend keys or containers. The
infrastructure state contains generated database and Azure service credentials;
the temporary handoff does not remove the need to protect both backends.

For each root, create an ignored `backend.tf` containing an empty backend
declaration:

```hcl
terraform {
  backend "azurerm" {}
}
```

Prepare two backend configuration files whose `key` values differ, then pass
them to the wrapper with:

```sh
export AZURE_INFRA_BACKEND_CONFIG=/secure/azure-infrastructure.hcl
export AZURE_PLATFORM_BACKEND_CONFIG=/secure/azure-platform.hcl
```

Local state is acceptable only for an isolated disposable rehearsal. Never use
the same backend key for both roots.

## Plan and apply both stages

Run from the repository root:

```sh
make azure-init
make azure-plan
make azure-apply
```

On an empty state, `azure-plan` always plans infrastructure and explains that
the platform plan is deferred because AKS outputs do not exist yet.
`azure-apply` then:

1. saves and applies the infrastructure plan;
2. reads the two sensitive handoff outputs without printing them;
3. saves and applies the platform plan; and
4. uses a temporary kubeconfig to check nodes, namespaces, and deployments.

After a successful apply, inspect the environment again with:

```sh
make azure-status
```

The default application endpoint is private. It resolves inside the Reducto
VNet and connected networks. Private Link is enabled by default for consumers
in other approved VNets or subscriptions.

The default ingress does not terminate TLS because private DNS names require a
customer-specific private PKI or upstream gateway. Configure a Kubernetes TLS
Secret and chart ingress settings, or terminate TLS at the approved gateway,
before exposing the service beyond a trusted development network.

## Application chart baseline

The current installer pin is Reducto chart `1.12.25`. It contains the optional
new Reducto architecture components, but they remain disabled by the chart
defaults. The planned chart `1.13` will make the new Reducto architecture and
additional microservices part of the default deployment. That chart does not
exist yet and is deliberately outside this fresh-install certification. When it
is available, validate its workload inventory, scheduling, autoscaling,
networking, storage, and upgrade path before changing the repository pin.

## Optional Azure Managed Redis

`enable_managed_redis` defaults to `false`, preserving the chart
`1.12.25` baseline while the new Reducto architecture is disabled. When enabled,
the infrastructure stage creates Azure Managed Redis with encrypted client
traffic, public network access disabled, a dedicated subnet, Private Endpoint,
and the `privatelink.redis.azure.net` private DNS zone and VNet link.

The generated TLS connection URL, including its access key, remains inside the
sensitive `platform_secrets` handoff and protected Terraform states. The wrapper
does not print it, and the platform passes it to the shared Reducto release as
`REDIS_URL`. Size `managed_redis_sku_name` for production throughput; high
availability is enabled by default.

## Agent-service sandbox (optional)

The Reducto agent service runs each agent session in a sandbox pod with no
network egress.
On AKS that is a [Pod Sandboxing](https://learn.microsoft.com/azure/aks/use-pod-sandboxing)
(Kata) pod on a dedicated node pool: each pod runs in its own lightweight VM
with its own guest kernel. `enable_agent_sandbox` (default `false`, in both
roots) installs the cluster side; the Reducto chart renders the sandbox
workloads. See [Agent sandbox](../reference/agent-sandbox.md) for the design and
for which piece Terraform owns and which the chart owns.

With the flags on, Terraform adds:

| Stage | Object | What it is |
| --- | --- | --- |
| Infrastructure | Network profile (`enable_cilium_dataplane`) | Azure CNI powered by Cilium: `network_data_plane` and `network_policy` `cilium`. The IP mode stays Azure CNI Node Subnet; `cilium_pod_cidr` opts a new cluster into Overlay |
| Infrastructure | Node pool `sandbox` | `workload_runtime = KataVmIsolation`, Azure Linux, `Standard_D8s_v5` (`agent_sandbox_node_pool_vm_size`), autoscaling 1 to 3 nodes, 256 GB OS disk, label `node-type=reducto-sandbox`, taint `reducto.ai/sandbox=true:NoSchedule`, surge upgrades (1 node, 60 min drain) |
| Platform | RuntimeClass `reducto-kata` | AKS `kata` handler, the pool's node selector and toleration, overhead `250m` CPU and the memory Microsoft lists for the pod VM size (`256Mi` at 2Gi; `agent_sandbox_runtime_class_overhead` overrides it) |
| Platform | CiliumClusterwideNetworkPolicy `reducto-agent-sandbox-egress-deny` | `egressDeny` to every entity, IMDS, and wireserver for every pod in the sandbox namespace. Cilium applies deny rules before allow rules, so a later allow cannot reopen egress |
| Platform | [`terraform/shared/agent-sandbox`](https://github.com/reductoai/reducto-onprem/tree/main/terraform/shared/agent-sandbox) | agent-sandbox controller v1.0.9 and CRDs (on the system pool), namespace `reducto-agent-sandbox` (restricted Pod Security Standard) with a zero-egress `deny-all`, and the admission policies. `CiliumNetworkPolicy` objects are refused in the sandbox namespace |
| Platform | Chart values | `agentService.sandboxProviders.k8sAgentSandbox` (`enabled`, namespace, `runtimeClassName: reducto-kata`, node selector, tolerations, `warmPools.pi.size`, CPU and memory requests equal to limits, `networkPolicy.createDenyAll: false`) |

The chart values are passed through the release's `extra_values` before
`reducto_extra_values_files`, so a deployment values file can override them.

### Prerequisites

- **Azure CNI powered by Cilium.** The sandbox's `deny-all` NetworkPolicy is
  only as strong as the engine that enforces it, including on the path from a
  pod to its own node, which Azure Network Policy Manager does not guarantee.
  Set `enable_cilium_dataplane = true`; the plan fails if `enable_agent_sandbox`
  is on without it.

    !!! warning "The Cilium change updates the data plane of an existing cluster"
        On a fresh install, set both flags and AKS creates the cluster with
        Cilium. On a cluster that this root created before (Azure CNI with
        Azure NPM), the change is an **in-place data plane update**: AKS
        replaces Azure NPM with Cilium and reimages every node pool at once.
        The IP mode does not change: the cluster stays on Azure CNI Node
        Subnet, and pods keep taking IPs of the AKS subnet. Turning
        `enable_cilium_dataplane` off again **replaces the cluster**. Turning
        `enable_agent_sandbox` off leaves Cilium in place on purpose.

        Run the update with the CLI in a **maintenance window**, then set the
        flag. Every node is reimaged, and the time grows with the node count:
        Reducto's two tests on clusters built from this root took 13 minutes
        and, with 7 nodes, 25 minutes. **NetworkPolicy is not enforced for
        part of it**, about 9 and 14 minutes in those tests: a pod loses Azure
        NPM's enforcement when its node is reimaged, and Cilium enforces only
        once the whole update has finished
        ([Update the data plane](https://learn.microsoft.com/azure/aks/upgrade-azure-cni)).
        It needs Azure CLI 2.52 or later and no Windows node pool.

        ```sh
        az aks show -g reducto -n reducto-aks --query networkProfile
        az aks update -g reducto -n reducto-aks \
          --network-dataplane cilium --network-policy cilium
        az aks show -g reducto -n reducto-aks \
          --query '{mode:networkProfile.networkPluginMode, dataplane:networkProfile.networkDataplane, policy:networkProfile.networkPolicy}'
        ```

        The last command must show no `mode` (`null`), `cilium`, and `cilium`.
        Then the infrastructure plan with `enable_cilium_dataplane = true`
        (and `cilium_pod_cidr` left unset) must show no change to
        `network_profile`, and nothing as `must be replaced`.

        Do not move the cluster to Azure CNI Overlay first. AKS refuses that
        while a network policy engine is on (`Cannot update cluster to Azure
        CNI Overlay while using network policies`), and it cannot change the IP
        mode and the data plane in one update.

    In Node Subnet mode the sandbox pods take IPs of the AKS subnet, like
    every other pod of the cluster. So a subnet allowlist (PostgreSQL, Azure AI
    Vision, Private Link) sees a sandbox pod as in-subnet: only Cilium, through
    the `deny-all` and the cluster-wide egress deny, keeps the sandbox pods
    away from those services. This root puts no network security group on the
    subnets and no firewall on PostgreSQL or the storage account, so there is
    no second network layer behind Cilium: a pod on the sandbox pool with no
    policy reaches the node's kubelet, IMDS, PostgreSQL, Redis, storage and
    Vision, and only their credentials stop it. Do not delete the sandbox
    policies or run other workloads on the pool. Size the subnet for the pool
    too: each node reserves an IP for every pod it can run.

    A **new** cluster can use Azure CNI Overlay instead: set `cilium_pod_cidr`
    (for example `10.244.0.0/16`) before the first apply. The CIDR must not
    overlap `address_space`, the AKS service CIDR (`10.0.0.0/16` by default),
    or any network routed to the VNet. Setting it on an existing cluster
    replaces the cluster.

- **Kubernetes 1.30 or later** (ValidatingAdmissionPolicy v1). The plan checks
  the cluster version.
- **A Pod Sandboxing VM size and quota.** The size must be generation 2,
  x86-64, and support nested virtualization (the Dsv5 family does; Arm64 sizes
  are refused by the plan). FIPS and Trusted Launch are not supported on the
  pool. Check regional quota for the family: up to
  `agent_sandbox_node_pool_max_count` x 8 vCPUs by default.
- **azurerm provider 4.78 or later**, which added `KataVmIsolation`. The
  infrastructure root requires it and the committed lock files pin 4.81.0; a
  working directory with an older lock file needs `terraform init -upgrade`.
- **Room on the system pool.** The controller runs two replicas with a hard
  per-node spread on the system pool. With the default add-ons the pool grew
  to four `Standard_D2s_v3` nodes in the end-to-end run, so keep
  `default_node_pool_max_count` at 5 (the default) or more.
- **A chart and images that carry the on-prem agent service.** The pinned
  chart (`1.12.25`, in `helm/reducto-values/CHART_VERSION`) is the first
  release that qualifies: it carries the on-prem settings and publishes
  `<version>-agent-service` and `<version>-agent-sandbox` beside the app image.
  If you set `reducto_helm_chart_version`, use `1.12.25` or later. The chart's
  values schema is closed, so an older chart does not ignore the sandbox
  values: the apply fails at the Helm release with a schema error, after
  Terraform has created the sandbox nodes and the controller.
- **A model provider key Secret** in the release namespace (`reducto`). The
  platform stage creates that namespace, so on a fresh install create it
  first; Terraform adopts it:

    ```sh
    kubectl create namespace reducto
    kubectl -n reducto create secret generic reducto-llm-keys --from-literal=OPENAI_API_KEY=...
    ```

    The values file below gives it to the API and worker pods (`envFrom`) and
    to the agent service (`providerKeys`).
- **Redis.** The streaq workers do not start without it, and a cluster built
  with the default `enable_managed_redis = false` has none. Set
  `enable_managed_redis = true` in the infrastructure stage, or
  `redis.enabled: true` in the values file for the chart's bundled Redis.
- **No image pull Secret to create** with Reducto's registry: the chart
  creates the license pull Secret in the sandbox namespace too. Only a mirror
  that needs its own credentials needs one
  (`k8sAgentSandbox.image.pullSecrets`). An ACR attached to the cluster needs
  none. The nodes pull the image, so the pods'
  zero egress does not affect pulls.
- **No storage access for the agent service.** The worker sends every input
  file in the session request and gets the outputs back in the response. The
  agent service and the sandbox use no object storage and no Azure API, so
  they need no Azure identity, no workload identity, and no storage role
  assignment.

### Turn it on

1. In the infrastructure tfvars:

    ```hcl
    enable_cilium_dataplane = true   # see the warning above
    enable_agent_sandbox    = true
    # agent_sandbox_node_pool_vm_size   = "Standard_D8s_v5"
    # agent_sandbox_node_pool_max_count = 3
    ```

2. In the platform tfvars:

    ```hcl
    enable_agent_sandbox = true
    # agent_sandbox_warm_pool_size = 2
    # agent_sandbox_cpu            = "1"
    # agent_sandbox_memory         = "2Gi"
    ```

3. Write the application settings into a values file, for example
   `agent-service-values.yaml`, and list it in `reducto_extra_values_files` in
   the platform tfvars. Terraform sets only the values that follow from the
   infrastructure; these are application settings, the same way the new
   Reducto architecture is a values file, and the file is layered last, so it
   can override anything above:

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
      # job for 5 minutes; 24Gi ran every job without a stall. A rollout
      # starts each new worker pod before it stops the old one, so the
      # application pool needs room for one more pod of each
      # (`reducto_node_pool_max_count`).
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
      -f helm/reducto-values/values.yaml -f helm/reducto-values/azure.yaml \
      -f /tmp/sandbox-stub.yaml -f /absolute/path/to/agent-service-values.yaml \
      --api-versions agents.x-k8s.io/v1beta1 \
      --api-versions extensions.agents.x-k8s.io/v1beta1 > /dev/null
    ```

    On an install that already runs the agent service, add the profile one
    apply after the sandbox provider, as the chart's agent-service docs
    describe ("Turn on k8s-agent-sandbox"). For gateway
    endpoints, capacity, telemetry, and the optional egress NetworkPolicy of the
    agent service, see the on-prem section of those docs.

4. Run `make azure-plan` and `make azure-apply`. The wrapper applies the
   infrastructure stage (network profile, sandbox pool) and then the platform
   stage (RuntimeClass, Cilium policy, shared module, chart values). Check
   that neither plan replaces anything. The platform plan fails with an
   explanation if the infrastructure stage has no sandbox pool.

`terraform -chdir=terraform/azure-platform output agent_sandbox` shows the
sandbox namespace, the RuntimeClass, and the controller version.

### Kata sizing

- **The pod memory limit is the fixed size of the pod VM,** and it stays
  charged to the node while the pod lives, idle warm-pool pods included. So
  Terraform sets the sandbox memory request equal to the limit
  (`agent_sandbox_memory`, default `2Gi`, the size the end-to-end run used; a
  Deep Extract session used under 100 MiB of it). Terraform takes the
  RuntimeClass memory overhead from Microsoft's reference table for that size
  (256Mi for a 2Gi VM, 374Mi for 4Gi, 512Mi for 8Gi).
- **A session that outgrows the VM is killed inside it.** The guest kernel
  kills the process; the pod stays `Running` with no restart and no event, so
  it does not show up as `OOMKilled`. Raise `agent_sandbox_memory` if sessions
  die without a trace.
- **The CPU limit sets the VM's vCPU count,** rounded up to whole vCPUs. So
  Terraform sets the CPU request equal to the limit too (`agent_sandbox_cpu`,
  default `1`), and the scheduler reserves what the VM gets.
- **Density is CPU-bound:** each pod reserves `agent_sandbox_cpu` plus the
  250m overhead. A `Standard_D8s_v5` node (8 vCPUs) holds 6 sandbox pods at
  the defaults. Count the warm pool and concurrent sessions against that when
  you set `agent_sandbox_node_pool_max_count` (3 nodes hold 18).

### OCR

Standard OCR on-prem uses the cloud OCR that is configured. This root wires
Azure AI Vision (`AZURE_VISION_ENDPOINT`, `AZURE_VISION_KEY`) into every
Reducto workload, and parse relies on it. Without a cloud
OCR, parse fails; then send `parsing.settings.ocr_system: "reducto"` in the
request.

### Verify

```sh
az aks get-credentials -g reducto -n reducto-aks
```

1. The cluster parts:

    ```sh
    az aks show -g reducto -n reducto-aks --query '{dataplane:networkProfile.networkDataplane, policy:networkProfile.networkPolicy}'
    az aks nodepool show -g reducto --cluster-name reducto-aks -n sandbox \
      --query '{runtime:workloadRuntime, os:osSku, size:vmSize}'          # KataVmIsolation, AzureLinux
    kubectl get runtimeclass reducto-kata -o jsonpath='{.handler}{"\n"}'   # kata
    kubectl get ciliumclusterwidenetworkpolicy reducto-agent-sandbox-egress-deny
    kubectl api-versions | grep -E '^(extensions\.)?agents\.x-k8s\.io/v1beta1$'   # two lines
    kubectl -n agent-sandbox-system rollout status deploy/agent-sandbox-controller
    kubectl get validatingadmissionpolicy | grep -E 'agent-sandbox|restrict-controller'
    kubectl -n reducto-agent-sandbox get networkpolicy deny-all -o yaml            # no egress key
    ```

2. Admission refuses a pod that is not sandboxed:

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
    ```

    The pod meets the restricted Pod Security Standard on purpose: a plain
    `kubectl run` is refused by Pod Security before the policy sees it.

3. A sandbox pod runs on the Kata guest kernel and reaches neither its own
   node, IMDS, wireserver, the API server, nor the internet. Every target line
   must say `blocked` (each connect waits up to 5 s). The first line, from
   `uname -r`, is the guest kernel (Microsoft's example is `6.6.96.mshv1`); it
   must differ from the node's kernel in `kubectl get nodes -l node-type=reducto-sandbox -o wide`:

    ```sh
    kubectl -n reducto-agent-sandbox apply -f - <<'EOF'
    apiVersion: v1
    kind: Pod
    metadata: { name: egress-probe }
    spec:
      runtimeClassName: reducto-kata   # adds the pool's nodeSelector and toleration
      automountServiceAccountToken: false
      restartPolicy: Never
      securityContext:
        runAsNonRoot: true
        runAsUser: 1000
        runAsGroup: 1000
        seccompProfile: { type: RuntimeDefault }
      containers:
        - name: probe
          image: mcr.microsoft.com/azurelinux/base/core:3.0   # any image with bash and timeout
          env:
            - name: HOST_IP
              valueFrom: { fieldRef: { fieldPath: status.hostIP } }
          command: ["bash", "-c"]
          args:
            - |
              uname -r
              for t in "$HOST_IP:10250" "$HOST_IP:22" "169.254.169.254:80" \
                       "168.63.129.16:80" "168.63.129.16:32526" \
                       "$KUBERNETES_SERVICE_HOST:$KUBERNETES_SERVICE_PORT" "1.1.1.1:443"; do
                if timeout 5 bash -c "exec 3<>/dev/tcp/${t%:*}/${t##*:}" 2>/dev/null; then
                  echo "OPEN    $t"; else echo "blocked $t"; fi
              done
          resources:
            limits: { cpu: "1", memory: 512Mi }
          securityContext:
            allowPrivilegeEscalation: false
            capabilities: { drop: [ALL] }
    EOF
    kubectl -n reducto-agent-sandbox wait --for=jsonpath='{.status.phase}'=Succeeded pod/egress-probe --timeout=180s
    kubectl -n reducto-agent-sandbox logs egress-probe
    kubectl -n reducto-agent-sandbox delete pod egress-probe
    ```

    Any `OPEN` line is a failed install: stop and fix it.

4. The warm pool is Ready on the sandbox nodes, and the agent service's smoke
   check passes (it creates a sandbox, runs a command, and checks that an
   outbound connect fails; exit code 0):

    ```sh
    kubectl -n reducto-agent-sandbox get sandboxwarmpool,pods -o wide
    kubectl -n reducto exec deploy/reducto-reducto-agent-service -- node dist/smoke.mjs --profile deep_extract
    ```

5. Run one request that uses the agent service and open its result.

### Operations

- **Node upgrades end sessions.** AKS has no do-not-disrupt, so a node-image
  or Kubernetes upgrade of the sandbox pool drains each node and ends the
  claimed sessions on it. The surge node lets the warm pool refill first;
  upgrade the pool at low traffic.
- **`kubectl port-forward` does not work for Kata pods.** The agent service
  connects by pod IP, and `kubectl exec` works.
- **Microsoft Defender for Containers does not assess Kata pods.**

### Turn it off

1. To roll back, remove `deep_extract` from `agentService.onPremFeatures`, or
   set `agentService.enabled: false`, in the values file and apply (Terraform
   runs `helm upgrade`). The chart updates the switches on the workers; there
   is no `env` value to change.
2. To remove the agent service, remove the agent-service values file from
   `reducto_extra_values_files` and apply, so the chart stops the agent service
   and the warm pool. Do this before step 3: with the agent service still on,
   the chart refuses to render without the sandbox provider. If that file also
   carries the workers' `envFrom` and streaq settings, keep those in another
   values file, or plain extract stops working.
3. Set the platform's `enable_agent_sandbox = false` and apply. Terraform
   removes the chart values, the controller and its CRDs, the Cilium policy,
   and the RuntimeClass. The sandbox namespace, its `deny-all`, and the
   `agent-sandbox-*` admission policies and bindings are apply-only and stay.
   Once the namespace is empty, delete it with
   `kubectl delete namespace reducto-agent-sandbox`, then the leftover
   policies and bindings
   (`kubectl get validatingadmissionpolicy,validatingadmissionpolicybinding | grep agent-sandbox`).
4. Set the infrastructure's `enable_agent_sandbox = false` and apply to remove
   the sandbox pool. Leave `enable_cilium_dataplane = true`: turning it off
   replaces the cluster.

`make azure-destroy` tears down an environment with the sandbox like any
other: the platform stage first, then the infrastructure.

## Destroy a disposable environment

The wrapper destroys platform resources before their cluster, then disables the
Azure data-resource management locks for the infrastructure teardown. It
requires an explicit acknowledgement:

```sh
export AZURE_ALLOW_DATA_DESTROY=true
make azure-destroy
```

Do not set this variable for a persistent environment without an approved data
backup and deletion review. Direct `terraform destroy` bypasses the repository
ordering and safety guard and is not the supported teardown workflow.

## How the legacy repository worked

The old `reducto-onprem-azure` repository put Azure infrastructure, Kubernetes
objects, Helm, and Private Link in one root and one state. Operators set the
subscription, chart credentials, name, and DNS values, then ran:

```sh
terraform init
terraform plan
terraform apply
```

Local state was the documented development default; its backend file was only a
commented example. That apparent one-step flow had two lifecycle races:

- Kubernetes, kubectl, and Helm providers read credentials from an AKS cluster
  being created by the same apply, so an empty-state bootstrap was unreliable.
- Private Link looked up the internal load balancer before AKS application
  routing was guaranteed to have created its frontend.

The legacy teardown also required operators to edit `prevent_destroy` lifecycle
blocks manually. The new roots remove the provider bootstrap cycle, explicitly
wait for the load-balancer frontend, and provide an ordered guarded teardown.

## Production choices

- Pin a supported `kubernetes_version` rather than following AKS's current
  stable default without review.
- Restrict the AKS API CIDRs; never retain `0.0.0.0/0` in production.
- Choose zone-redundant PostgreSQL and an appropriate Storage replication type.
- Keep `protect_data_resources = true` and test the guarded recovery procedure.
- Put the public Storage endpoint behind firewall rules or a Private Endpoint
  when the operator/CI bootstrap path has been designed.
- Configure authenticated Reducto API access and private-PKI or gateway TLS.
- Test database restores and Private Link consumer onboarding before cutover.
