# Install on AWS (EKS)

Deploy Reducto into an AWS account on EKS.

## Prerequisites

### Tools
- Terraform 1.11+ (the RDS module uses write-only attributes that require 1.11)
- AWS CLI, authenticated (`aws sso login` or equivalent)
- `kubectl`
- `helm` 3.8+ (only if running the local lint/render scripts)

### AWS account
- An AWS account you control (recommended: dedicated account per environment)
- Permissions to create VPCs, EKS clusters, RDS instances, S3 buckets, IAM roles

### Quota
- EC2 CPUs for the fixed `m5.large` system node group (at least 3 nodes, so
  ~6 vCPUs baseline)
- EC2 capacity for Karpenter's compute-optimized application nodes. The
  default NodePool requests amd64 Nitro `c`-family instances with 8 or 16
  vCPUs; workload capacity is created dynamically as Reducto pods are
  scheduled.

The `m5.large` nodes are general-purpose system capacity for cluster add-ons,
not the recommended Reducto worker shape. Reducto application workloads use
the Karpenter-managed compute-optimized `c` family. Do not size the cluster by
assuming that the small system pool will run the full application workload.
- If you enable GPU workloads: `p5.48xlarge` quota in your region (needs to be requested)
- RDS Proxy connections in your region

### Credentials for the Reducto chart
You need a username/password pair for `oci://registry.reducto.ai/reducto-api/reducto`. Request these from Reducto if you don't already have them.

### Cloudflare for TLS
Managed TLS is optional. If you enable cert-manager, you need a scoped
Cloudflare API token that can edit the DNS zone for `reducto_host`.

### Slack for alerting
Alertmanager posts to Slack — grab an incoming webhook URL from your Slack workspace.

## Install

### 1. Clone and enter the AWS root module

```sh
git clone https://github.com/reductoai/reducto-onprem.git
cd reducto-onprem/terraform/aws
```

### 2. Configure Terraform state

```sh
aws s3 mb s3://reducto-tfstate-<your-suffix> --region us-east-1
cp backend.tf.example backend.tf
# edit backend.tf to reference your bucket
```

### 3. Create `terraform.tfvars`

```sh
cp terraform.tfvars.example terraform.tfvars
```

Minimum required settings:

```hcl
reducto_host               = "reducto.yourdomain.com"
reducto_helm_repo_username = "your-registry-username"
reducto_helm_repo_password = "your-registry-password"
slack_webhook_url          = "https://hooks.slack.com/services/..."

# Optional: enable cert-manager + Cloudflare DNS01 TLS.
# enable_cert_manager  = true
# cloudflare_api_token = "your-cloudflare-dns01-token"
```

### Organization-required tags

`tags` defaults to `{}`. Set it when an AWS Organizations SCP or internal
policy requires tags on resource-creation requests. The AWS provider applies
the map as default tags to supported Terraform-managed AWS resources, and the
module also passes it into Karpenter's `EC2NodeClass` for dynamically created
instances.

For example, an organization might require:

```hcl
tags = {
  "environment"         = "dev"
  "data-classification" = "internal"
}
```

These keys and values are examples, not Reducto installer defaults. Match the
customer's own tagging policy.

Notable optional settings:

| Variable | Default | What it's for |
| --- | --- | --- |
| `region` | `us-east-1` | AWS region |
| `cluster_name` | `reducto-ai` | EKS cluster name |
| `tags` | `{}` | Customer/account-required tags, including tags enforced at resource creation |
| `vpc_cidr` | `10.125.0.0/16` | VPC CIDR |
| `cluster_endpoint_public_access` | `false` | Keep the EKS API private by default; set true only with restricted CIDRs |
| `cluster_endpoint_public_access_cidrs` | `[]` | Office/VPN egress ranges when public API access is explicitly enabled |
| `enable_cert_manager` | `false` | Install cert-manager + Cloudflare DNS01 TLS |
| `db_deletion_protection` | `true` | Blocks accidental RDS deletion |
| `enable_elasticache` | `false` | Opt in to private, TLS-enabled ElastiCache for Valkey for the new Reducto architecture and other Redis-backed features |
| `reducto_helm_chart_version` | `null` | `null` = use the version in `helm/reducto-values/CHART_VERSION` (what CI tests against). Override only to pilot a newer chart release. |
| `datadog_api_key` | `""` | Leave empty to skip Datadog |
| `enable_nvidia_device_plugin` | `false` | Turn on to install the NVIDIA device plugin |
| `enable_gpu_managed_node_group` | `false` | Add the `system_gpu` (p5.48xlarge) node group |
| `enable_vllm_stack` | `false` | Deploy the vLLM production stack |
| `enable_otel_collector` | `false` | Deploy the OpenTelemetry collector |
| `enable_agent_sandbox` | `false` | Install the agent-service sandbox (gVisor sandbox nodes, controller). Requires `sandbox_ami_id`; enforces every NetworkPolicy in the cluster. See [Agent-service sandbox](#agent-service-sandbox-optional). |

With the defaults, the EKS API endpoint is private and the Terraform runner
must have VPC connectivity. For a runner outside the VPC, explicitly set
`cluster_endpoint_public_access = true` and provide only its office/VPN egress
CIDR; never use `0.0.0.0/0`.

Full variable reference: [docs/reference/terraform-aws.md](../reference/terraform-aws.md).

### 4. Apply

```sh
terraform init
terraform plan
terraform apply
```

First apply takes ~20–25 minutes (VPC, EKS, RDS, RDS Proxy, Karpenter, ingress-nginx, optional cert-manager, monitoring stack, Reducto chart).

### 5. Point DNS at the ingress

```sh
aws eks update-kubeconfig --region us-east-1 --name reducto-ai
kubectl -n ingress-nginx get svc ingress-nginx-controller -o yaml | yq '.status.loadBalancer.ingress[0].hostname'
```

Create a CNAME record for `var.reducto_host` pointing at that NLB hostname. If
cert-manager is enabled, it provisions a Let's Encrypt certificate through the
Cloudflare DNS01 solver once the DNS is resolvable. Otherwise configure TLS at
an upstream gateway or supply certificates through your ingress workflow.

### 6. Verify

```sh
curl -sf https://reducto.yourdomain.com/health
```

## Optional features

### Managed Valkey/Redis

The chart `1.12.25` baseline does not require Redis while the new Reducto
architecture remains disabled. Enable the managed service explicitly when
piloting the new Reducto architecture or another Redis-backed feature:

```hcl
enable_elasticache = true
```

The installer creates an encrypted ElastiCache for Valkey replication group in
the private subnets, permits access only from EKS nodes, generates an AUTH
token, and passes its credential-bearing TLS URL to the chart as `REDIS_URL`
and `ELASTICACHE_URL`. Production defaults include one replica and seven days
of snapshots. The URL and token are sensitive Terraform state values and are
not emitted as outputs; the hostname-only output is available for connectivity
diagnostics. Protect the state backend with encryption and tightly scoped
access.

### GPU + vLLM

```hcl
enable_gpu_managed_node_group = true    # adds the p5.48xlarge node group
enable_nvidia_device_plugin   = true    # installs the device plugin DaemonSet
enable_vllm_stack             = true    # deploys the vLLM Helm chart
vllm_stack_hf_token           = "hf_..." # Hugging Face token for model pulls
```

See [docs/operations/gpu-and-vllm.md](../operations/gpu-and-vllm.md) for details.

### OpenTelemetry collector with remote ingest

```hcl
enable_otel_collector = true
otel_host             = "otel.yourdomain.com"
otel_auth_token       = "bearer-token-for-ingest"
otel_datadog_api_key  = "dd-api-key-for-export"
```

## Agent-service sandbox (optional)

The Reducto agent service runs each agent session in a sandbox pod with no
network egress.
On EKS that is a gVisor (`runsc`) pod on dedicated, tainted sandbox nodes.
`enable_agent_sandbox` (default `false`) installs the cluster side; the Reducto
chart renders the sandbox workloads. See
[Agent sandbox](../reference/agent-sandbox.md) for the design and for which
piece Terraform owns and which the chart owns.

With the flag on, Terraform adds:

| Object | What it is |
| --- | --- |
| RuntimeClass `gvisor` | Handler `runsc`. Its scheduling block adds the node selector `node-type=reducto-sandbox` and the toleration `reducto.ai/sandbox=true:NoSchedule` to every pod that uses it, and its pod overhead (50m CPU, 100Mi) covers the gVisor sentry |
| Sandbox nodes | Karpenter NodePool and EC2NodeClass `reducto-sandbox` (default), or an EKS managed node group `sandbox` (`sandbox_node_provisioner = "managed_node_group"`). They boot `sandbox_ami_id`, carry the label and taint above, are on-demand only (Karpenter: Nitro `c`/`m`/`r`, generation 7 or later, 2 to 31 vCPUs), and have an encrypted 150 GiB gp3 root volume. The Karpenter nodes get their own IAM role, `reducto-sandbox-node-<cluster>`, which can only join the cluster and pull images |
| Node user data | A nodeadm `NodeConfig` that registers the `runsc` containerd runtime at `sandbox_runsc_path`, and the `sandbox-node-firewall` systemd unit (`enable_sandbox_node_firewall`, default on): an iptables rule that drops new connections from pods to their own node. NetworkPolicy on EKS does not filter that path, so without it a sandbox pod reaches the kubelet, sshd, kube-proxy, and aws-node ports of its node |
| VPC CNI `enableNetworkPolicy` | Turns on the VPC CNI network policy agent, which enforces the sandbox `deny-all` |
| KMS grant | Only when the AMI belongs to another account (see the prerequisites): inline policy `SandboxAmiOwnerKmsViaEc2` on the Karpenter controller role, or, with a managed node group, a KMS grant on `sandbox_ami_kms_key_arn` for the EC2 Auto Scaling service-linked role |
| IRSA trust | The Reducto role's trust (`system:serviceaccount:reducto*:*`) excludes the sandbox namespace, which also matches `reducto*` |
| [`terraform/shared/agent-sandbox`](https://github.com/reductoai/reducto-onprem/tree/main/terraform/shared/agent-sandbox) | agent-sandbox controller v1.0.9 and CRDs (on the `system` node group), namespace `reducto-agent-sandbox` (restricted Pod Security Standard) with a zero-egress `deny-all`, and the admission policies |
| Chart values | `agentService.sandboxProviders.k8sAgentSandbox` (`enabled`, namespace, `runtimeClassName: gvisor`, node selector, tolerations, `warmPools.pi.size`, `networkPolicy.createDenyAll: false`) |

### Prerequisites

- **The sandbox AMI.** An AL2023 EKS-optimized image (nodeadm bootstrap) for
  the cluster's Kubernetes version with `runsc` and `containerd-shim-runsc-v1`
  baked in; nothing is downloaded at node boot. Reducto builds it in its node
  image pipeline and shares it with your account; ask for the AMI ID for your
  region and Kubernetes version. Rebuild and update `sandbox_ami_id` when you
  upgrade the cluster's Kubernetes version.
- **The AMI's KMS key.** A shared AMI's snapshots are encrypted with the
  owner's KMS key (`alias/node-ami`). The key owner's key policy must allow
  your account, and launching it with an encrypted root volume also needs an
  IAM grant on your side. Terraform looks up the AMI owner and, when it is not
  your account, adds that grant to the Karpenter controller role; without it,
  every sandbox node is terminated at launch with
  `Client.InvalidKMSKey.InvalidState`. With
  `sandbox_node_provisioner = "managed_node_group"`, EC2 Auto Scaling launches
  the nodes with its service-linked role, which needs a KMS grant on the key
  itself. Set `sandbox_ami_kms_key_arn` to the key ARN that Reducto gives you
  with the AMI ID, and Terraform creates the grant; the plan fails with an
  explanation if it is missing. Terraform calls the AWS CLI for this
  (`aws kms create-grant`, and `retire-grant` when you turn the node group
  off), because your account may not list the grants of a key it does not own.
  The CLI must be on the `PATH` of the machine that runs Terraform, with the
  same credentials.
- **Kubernetes 1.30 or later** (ValidatingAdmissionPolicy v1). This root runs
  1.35.
- **A chart and images that carry the on-prem agent service.** The pinned
  chart (`1.12.25`, in `helm/reducto-values/CHART_VERSION`) is the first
  release that qualifies: it carries the on-prem settings and publishes
  `<version>-agent-service` and `<version>-agent-sandbox` beside the app image.
  If you set `reducto_helm_chart_version`, use `1.12.25` or later. The chart's
  values schema is closed, so an older chart does not ignore the sandbox
  values: the apply fails at the Helm release with a schema error, after
  Terraform has created the sandbox nodes and the controller.
- **The new Reducto architecture.** The agent service's callers are the streaq
  workers, which need Redis (`enable_elasticache = true`).
- **A model provider key Secret** in the release namespace (`reducto`).
  Terraform creates that namespace, so on a fresh install create it first;
  Terraform adopts it:

    ```sh
    kubectl create namespace reducto
    kubectl -n reducto create secret generic reducto-llm-keys --from-literal=OPENAI_API_KEY=...
    ```

    The values file below gives it to the API and worker pods (`envFrom`) and
    to the agent service (`providerKeys`). Pods that start before the Secret
    exists wait in `CreateContainerConfigError` and recover once it does.
- **No image pull Secret to create** with Reducto's registry: the chart
  creates the license pull Secret in the sandbox namespace too. Only a mirror
  that needs its own credentials needs one
  (`k8sAgentSandbox.image.pullSecrets`).
- **No storage access for the agent service.** The worker sends every input
  file in the session request and gets the outputs back in the response. The
  agent service and the sandbox use no object storage and no AWS API, so they
  need no IAM.
- **Tags are optional.** The sandbox EC2NodeClass gets the same `tags` as the
  default one. Reducto's own AWS organization requires cost tags at resource
  creation, so its test installs set them; your account needs them only if
  your own policy does (see [Organization-required tags](#organization-required-tags)).

### Existing clusters

Turning the flag on replaces nothing: it adds resources and updates the
`vpc-cni` add-on configuration and the Reducto role's trust policy in place.
Check the plan: no `must be replaced` on the EKS cluster, the `system` node
group, or `module.karpenter.aws_iam_role_policy_attachment.node`. If the plan
replaces those policy attachments, stop: with the node role's policies
detached, the `vpc-cni` update cannot pull its image and the apply hangs. (To
recover a cluster where that happened, attach the three policies of the
Karpenter node role again with `aws iam attach-role-policy`, and delete the
stuck `aws-node` pod.)

!!! warning "NetworkPolicy enforcement is cluster-wide"
    `enableNetworkPolicy` makes the VPC CNI enforce **every** NetworkPolicy in
    the cluster, not only the sandbox ones. Policies that were inert before
    start dropping traffic. List them first:
    `kubectl get networkpolicy -A`.

Changing `sandbox_ami_id`, `sandbox_runsc_path`, or
`enable_sandbox_node_firewall` replaces the sandbox nodes (Karpenter drift, or
a managed node group rolling update). Warm-pool and session pods carry
`karpenter.sh/do-not-disrupt`, so Karpenter waits for them up to
`sandbox_node_termination_grace_period` (default `4h30m`, above the 4 h
Deep Extract deadline) and then removes the node, which ends any session still
on it. A node created before that setting existed has no grace period and is
never replaced on its own: delete its pods
(`kubectl -n reducto-agent-sandbox delete pod --field-selector spec.nodeName=<node>`)
when no session runs.

Changing `sandbox_node_provisioner` removes the old sandbox pool before the
new one exists. Remove the agent service from the release first (step 2 of
[Turn it off](#turn-it-off)), apply the change, then add it back: with
warm-pool pods still running, the apply waits on the node drain and fails.

### Turn it on

1. In `terraform.tfvars`:

    ```hcl
    enable_elasticache   = true
    enable_agent_sandbox = true
    sandbox_ami_id       = "ami-0123456789abcdef0"
    # sandbox_node_provisioner     = "managed_node_group"  # default "karpenter"
    # sandbox_managed_node_group   = { instance_types = ["m7i.2xlarge"], min_size = 2, max_size = 2, desired_size = 2 }  # fixed size
    # sandbox_ami_kms_key_arn      = "arn:aws:kms:..."     # managed node group with a shared AMI
    # enable_sandbox_node_firewall = true                  # default
    # agent_sandbox_warm_pool_size = 2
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
      # worker can sit at its memory threshold after a parse and stall the
      # next job for 5 minutes (seen on GKE and AKS); 24Gi ran every job
      # without a stall.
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
      -f helm/reducto-values/values.yaml -f helm/reducto-values/aws.yaml \
      -f /tmp/sandbox-stub.yaml -f /absolute/path/to/agent-service-values.yaml \
      --api-versions agents.x-k8s.io/v1beta1 \
      --api-versions extensions.agents.x-k8s.io/v1beta1 > /dev/null
    ```

    On an install that already runs the agent service, add the profile one
    apply after the sandbox provider, as the chart's agent-service docs
    describe ("Turn on k8s-agent-sandbox"). For gateway
    endpoints, capacity, telemetry, and the optional egress NetworkPolicy of the
    agent service, see the on-prem section of those docs.

3. Plan and apply as in [Apply](#4-apply). Check that the plan replaces
   nothing.

`terraform output agent_sandbox` shows the AMI and its owner, the namespace,
and the `k8sAgentSandbox` values that Terraform passes to the chart.

### Verify

1. The cluster parts:

    ```sh
    kubectl get runtimeclass gvisor
    kubectl get nodes -l node-type=reducto-sandbox
    kubectl api-versions | grep -E '^(extensions\.)?agents\.x-k8s\.io/v1beta1$'   # two lines
    kubectl -n agent-sandbox-system rollout status deploy/agent-sandbox-controller
    kubectl get validatingadmissionpolicy | grep -E 'agent-sandbox|restrict-controller'
    kubectl -n reducto-agent-sandbox get networkpolicy deny-all -o yaml            # no egress key
    kubectl -n kube-system get ds aws-node -o jsonpath='{.spec.template.spec.containers[*].name}'   # includes aws-eks-nodeagent
    ```

    With the Karpenter provisioner, sandbox nodes start only when the warm
    pool asks for them, so `get nodes` can be empty until the chart deploy.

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

3. Isolation probe. The `deny-all` and the node firewall apply to every pod
   in the namespace, so a throwaway pod there sees what a sandbox sees. It
   must reach neither DNS, the internet, the API server, the instance
   metadata service, EKS Pod Identity, its own node, nor another node, and it
   must run on the gVisor kernel. Every target line must say `closed` (each
   connect waits up to 3 s):

    ```sh
    OTHER_NODE_IP=$(kubectl get nodes -l worker-type=system -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
    kubectl -n reducto-agent-sandbox apply -f - <<EOF
    apiVersion: v1
    kind: Pod
    metadata: { name: isolation-probe }
    spec:
      runtimeClassName: gvisor
      automountServiceAccountToken: false
      restartPolicy: Never
      nodeSelector: { node-type: reducto-sandbox }
      tolerations:
        - { key: reducto.ai/sandbox, operator: Equal, value: "true", effect: NoSchedule }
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
              echo "kernel \$(uname -r): \$(dmesg 2>/dev/null | head -1)"
              # The VPC CNI applies a new pod's policies a few seconds after it
              # starts (standard mode), so an immediate probe reads as open.
              sleep 10
              if timeout 5 nslookup amazonaws.com >/dev/null 2>&1; then echo "OPEN   dns"; else echo "closed dns"; fi
              for t in \$HOST_IP:10250 \$HOST_IP:22 \$HOST_IP:10256 \$HOST_IP:61678 \
                       169.254.169.254:80 169.254.170.23:80 \$KUBERNETES_SERVICE_HOST:443 \
                       ${OTHER_NODE_IP}:10250 1.1.1.1:443; do
                if nc -w 3 \${t%:*} \${t#*:} </dev/null 2>/dev/null; then echo "OPEN   \$t"; else echo "closed \$t"; fi
              done
    EOF
    kubectl -n reducto-agent-sandbox wait --for=jsonpath='{.status.phase}'=Succeeded pod/isolation-probe --timeout=600s
    kubectl -n reducto-agent-sandbox logs isolation-probe
    kubectl -n reducto-agent-sandbox delete pod isolation-probe
    ```

    The first sandbox node can take a few minutes to start. The node pulls
    `busybox` (the pod itself has no egress); mirror it to your registry if
    the nodes cannot reach Docker Hub. An `OPEN` line means the cluster is not
    fit for the sandbox: do not turn on the agent service. If an
    `$HOST_IP` target is `OPEN`, the node firewall is off or did not install
    (`journalctl -u sandbox-node-firewall` on the node). Under gVisor the kernel
    line shows the gVisor boot log (`Starting gVisor...`), not the node's
    kernel.

4. After the chart deploy, the agent service starts only when its own check of
   the sandbox namespace passes. Then the smoke script runs end to end: one
   model call through the agent service, a claim from the warm pool, `echo` in
   the sandbox, an outbound connect that must fail, and the release of the
   claim. Exit code 0 is a pass:

    ```sh
    kubectl -n reducto-agent-sandbox get sandboxwarmpool,sandbox -o wide
    kubectl -n reducto logs deploy/reducto-reducto-agent-service | grep sandbox.providers
    kubectl -n reducto exec deploy/reducto-reducto-agent-service -- node dist/smoke.mjs --profile deep_extract
    ```

    Then run one request that uses the agent service (the API wants a bearer
    token; see [Authentication](../operations/auth.md)). A finished request
    shows a claimed sandbox that is released afterwards, and the warm pool
    refills.

### Caveats

- **A new sandbox pod has open egress for its first seconds.** The VPC CNI
  applies a new pod's policies 2 to 4 seconds after it starts (its default
  `standard` mode); until then the pod can reach the internet. It gets no
  credentials from the instance metadata service in that window (IMDSv2, hop
  limit 1), and the node firewall still covers its own node. Warm-pool pods
  sit idle long past it, so only a session that starts on a cold pod runs
  inside the window: keep `agent_sandbox_warm_pool_size` above your usual
  concurrency. The CNI's `strict` mode closes the window but cuts DNS for
  every pod in the cluster that no NetworkPolicy allows, so this root does not
  set it.
- **A managed node group has a fixed size.** It starts with `desired_size`
  nodes and nothing in this root scales it (Karpenter skips managed node
  groups, and there is no cluster autoscaler). Terraform ignores a later
  change of `desired_size`; resize with `aws eks update-nodegroup-config`.
  Karpenter, the default, scales the sandbox nodes with the warm pool.

### Troubleshooting

- **Sandbox nodes terminate right after launch** with
  `Client.InvalidKMSKey.InvalidState` (Karpenter logs, or the EC2 console's
  state reason), or a managed node group ends `CREATE_FAILED` with it after
  about half an hour: the AMI owner's key does not allow your account, or the
  grant is missing. `terraform output agent_sandbox` shows the owner the plan
  saw.
- **Sandbox pods stuck in `ContainerCreating`** with a runtime handler error:
  the node did not register `runsc`. Check `journalctl -u nodeadm-config` on
  the node; the AMI must have `runsc` at `sandbox_runsc_path`.
- **The agent service fails its start check** ("no NetworkPolicy that denies
  all egress", or "has a NetworkPolicy with an egress rule"): the `deny-all`
  is missing, the chart's namespace is not `agent_sandbox_namespace`, or
  another policy in the namespace has an egress rule.

### Turn it off

1. To roll back, remove `deep_extract` from `agentService.onPremFeatures`, or
   set `agentService.enabled: false`, in the values file and apply (Terraform
   runs `helm upgrade`). The chart updates the switches on the workers; there
   is no `env` value to change.
2. To remove the agent service, remove the agent-service settings from the
   values file (at least `agentService.enabled` and the profile) and apply.
   The chart removes the agent service, the warm pools, and their sandbox pods.
3. Delete the sandbox namespace, and wait until it is gone:

    ```sh
    kubectl delete namespace reducto-agent-sandbox --wait
    ```

    Do this before the next step. The VPC CNI puts the finalizer
    `networking.k8s.aws/resources` on the namespace's NetworkPolicies, and only
    its policy controller removes it. Once step 4 turns enforcement off, the
    namespace hangs in `Terminating`. The admission lock on `deny-all` lets
    the delete through when the whole namespace goes.
4. Set `enable_agent_sandbox = false` and apply. Terraform removes the
   controller and its CRDs, the RuntimeClass, the sandbox pool (Karpenter
   drains and terminates its nodes), the sandbox node role, the KMS grant, and
   the trust exclusion,
   and turns NetworkPolicy enforcement off for the whole cluster. The plan
   lists the namespace, its `deny-all`, and the admission policies as
   `will be destroyed`, but Terraform leaves them in place on purpose: delete
   the leftover `agent-sandbox-*` ValidatingAdmissionPolicies and their
   bindings by hand.

## Tear down

```sh
terraform apply -var db_deletion_protection=false
terraform destroy
```

With the agent sandbox on, `terraform destroy` removes the Reducto release
before the sandbox controller, and the sandbox nodes before the VPC. If you
tear down by hand, or a destroy stopped part way, keep that order: uninstall
the Reducto release first (`helm -n reducto uninstall reducto`) and wait until
`kubectl -n reducto-agent-sandbox get pods` is empty, so the controller is
still there to remove the sandbox pods; delete the `ingress-nginx` LoadBalancer
Service while the AWS Load Balancer Controller still runs, so its NLB does not
hold the VPC; then destroy the rest.

`aws_s3_bucket.reducto_storage` has `prevent_destroy = true`, RDS creates a final
snapshot, and Secrets Manager and KMS use delayed deletion. Before a full
teardown, decide which retained data must be preserved. To let Terraform remove
the S3 bucket, empty it (or temporarily set `force_destroy = true`), remove the
`prevent_destroy` lifecycle rule, and review a saved destroy plan. Deleting the
bucket manually does not by itself remove Terraform's lifecycle guard from the
configuration.

## Troubleshooting

- **AWS auth errors** — the EKS auth uses `aws eks get-token`; make sure the AWS CLI is installed and authenticated in the shell running Terraform.
- **Karpenter pods stuck pending** — check `karpenter.sh/discovery` tags on the private subnets match `var.cluster_name`. The VPC module sets these automatically; custom VPCs may need manual tagging.
- **cert-manager says "no matching issuer"** — the Cloudflare DNS01 flow needs `reducto_host` to be in a zone the API token can edit. Double-check the token's scope.

For anything else, file an issue on [github.com/reductoai/reducto-onprem](https://github.com/reductoai/reducto-onprem/issues).
