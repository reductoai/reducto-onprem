# Kubernetes side of the on-prem agent-service sandbox
# (enable_agent_sandbox). The infrastructure stage owns the Kata node pool and
# Azure CNI powered by Cilium (enable_cilium_dataplane) and hands them over in
# infrastructure.agent_sandbox.
#
#   - the reducto-kata RuntimeClass on the AKS kata handler;
#   - a CiliumClusterwideNetworkPolicy that denies all egress from the sandbox
#     namespace, whatever allow policy is added later;
#   - terraform/shared/agent-sandbox: controller + CRDs, sandbox namespace with
#     its zero-egress deny-all, admission policies;
#   - the infrastructure-derived chart values (local.agent_sandbox_values,
#     passed to the release in addons.tf).

locals {
  # Stand-in when the infrastructure handoff has no agent_sandbox, so the plan
  # fails on the RuntimeClass precondition with an explanation rather than on
  # a null attribute access.
  agent_sandbox_missing = {
    node_pool_id   = ""
    node_labels    = { "node-type" = "reducto-sandbox" }
    node_taint     = { key = "reducto.ai/sandbox", value = "true", effect = "NoSchedule" }
    network_policy = ""
  }
  agent_sandbox_infra = !var.enable_agent_sandbox ? null : (
    var.infrastructure.agent_sandbox != null ? var.infrastructure.agent_sandbox : local.agent_sandbox_missing
  )

  agent_sandbox_runtime_class = "reducto-kata"
  agent_sandbox_toleration = var.enable_agent_sandbox ? {
    key      = local.agent_sandbox_infra.node_taint.key
    operator = "Equal"
    value    = local.agent_sandbox_infra.node_taint.value
    effect   = local.agent_sandbox_infra.node_taint.effect
  } : null

  # Host-side memory overhead by pod VM size, from Microsoft's reference table
  # for kata-vm-isolation (Learn, "Considerations for pod sandboxing"). Too
  # little overhead under-reserves the node; the next size up is the safe pick.
  agent_sandbox_memory_mi = (
    endswith(var.agent_sandbox_memory, "Gi")
    ? tonumber(trimsuffix(var.agent_sandbox_memory, "Gi")) * 1024
    : tonumber(trimsuffix(var.agent_sandbox_memory, "Mi"))
  )
  agent_sandbox_overhead_table = [
    { max_mi = 128, overhead = "16Mi" },
    { max_mi = 256, overhead = "32Mi" },
    { max_mi = 1024, overhead = "128Mi" },
    { max_mi = 2048, overhead = "256Mi" },
    { max_mi = 4096, overhead = "374Mi" },
    { max_mi = 8192, overhead = "512Mi" },
    { max_mi = 32768, overhead = "640Mi" },
    { max_mi = 65536, overhead = "768Mi" },
    { max_mi = 98304, overhead = "896Mi" },
  ]
  agent_sandbox_overhead_memory = coalesce(
    var.agent_sandbox_runtime_class_overhead.memory,
    concat([for row in local.agent_sandbox_overhead_table : row.overhead if local.agent_sandbox_memory_mi <= row.max_mi], ["1Gi"])[0],
  )
}

# RuntimeClass for the sandbox pods on the AKS Kata handler. AKS ships a
# built-in kata-vm-isolation class; Microsoft documents custom classes on the
# same handler. This one also carries the sandbox pool's nodeSelector and
# toleration, so the RuntimeClass admission plugin adds them to each pod. The
# e2e run verified the custom class and needed no `az aks update` reconcile.
#
# Kata sizing: the pod memory limit is the fixed size of the pod VM and stays
# charged to the node while the pod lives; CPU limits round up to whole vCPUs.
# The overhead covers only the host-side components.
resource "kubectl_manifest" "agent_sandbox_runtime_class" {
  count = var.enable_agent_sandbox ? 1 : 0

  yaml_body = yamlencode({
    apiVersion = "node.k8s.io/v1"
    kind       = "RuntimeClass"
    metadata = {
      name = local.agent_sandbox_runtime_class
    }
    handler = "kata"
    overhead = {
      podFixed = {
        cpu    = var.agent_sandbox_runtime_class_overhead.cpu
        memory = local.agent_sandbox_overhead_memory
      }
    }
    scheduling = {
      nodeSelector = local.agent_sandbox_infra.node_labels
      tolerations  = [local.agent_sandbox_toleration]
    }
  })

  server_side_apply = true
  force_conflicts   = true
  wait              = true

  lifecycle {
    precondition {
      condition     = var.infrastructure.agent_sandbox != null
      error_message = "enable_agent_sandbox needs the infrastructure stage applied with enable_cilium_dataplane = true and enable_agent_sandbox = true first; infrastructure.agent_sandbox is empty."
    }
    # The sandbox boundary is a NetworkPolicy object; an engine that does not
    # enforce it on the pod -> own node path would leave the sandboxes open.
    precondition {
      condition     = try(var.infrastructure.agent_sandbox.network_policy, "") == "cilium"
      error_message = "The agent sandbox needs Azure CNI powered by Cilium; the cluster reports network policy ${coalesce(try(var.infrastructure.agent_sandbox.network_policy, null), "none")}."
    }
  }
}

# Egress deny for every endpoint in the sandbox namespace. NetworkPolicies are
# additive allow-lists, so the module's deny-all holds only while nobody adds
# an allow (a stray NetworkPolicy, a CiliumNetworkPolicy, a cluster-wide
# policy, or a Managed SandboxTemplate). Cilium evaluates deny rules before
# allow rules, so this keeps egress closed whatever is added later. Replies on
# connections the pod accepted (agent service on 8080/9090, kubelet probes)
# are not new egress flows and are unaffected.
#
# With no egress rule, Cilium denies the pod's own node (kubelet, NodePorts,
# hostPorts), IMDS (169.254.169.254), and wireserver (168.63.129.16) at the
# pod's endpoint, like the internet; NSGs cannot, because pod -> own node
# traffic never leaves the host, and in the default Node Subnet mode a sandbox
# pod has an IP of the AKS subnet like any node (in Overlay mode its egress is
# SNATed to the node IP), so no NSG rule can tell it apart.
# The install guide's probe pod and smoke script are the end-to-end checks.
resource "kubectl_manifest" "agent_sandbox_cilium_egress_deny" {
  count = var.enable_agent_sandbox ? 1 : 0

  yaml_body = yamlencode({
    apiVersion = "cilium.io/v2"
    kind       = "CiliumClusterwideNetworkPolicy"
    metadata = {
      name = "${module.agent_sandbox[0].sandbox_namespace}-egress-deny"
    }
    spec = {
      description = "Reducto agent sandbox: no egress from ${module.agent_sandbox[0].sandbox_namespace}, whatever allow policy exists."
      endpointSelector = {
        matchLabels = {
          "k8s:io.kubernetes.pod.namespace" = module.agent_sandbox[0].sandbox_namespace
        }
      }
      egressDeny = [
        # Everything: world, cluster, host (own node), remote-node, kube-apiserver.
        { toEntities = ["all"] },
        # Named again so the intent survives an edit of the rule above.
        { toCIDR = ["169.254.169.254/32", "168.63.129.16/32"] },
      ]
    }
  })

  server_side_apply = true
  wait              = true
}

module "agent_sandbox" {
  source = "../shared/agent-sandbox"
  count  = var.enable_agent_sandbox ? 1 : 0

  # Gate on the sandbox pool and the RuntimeClass, not depends_on (which would
  # defer the module's manifest data sources and break their for_each).
  cluster_ready = [
    local.agent_sandbox_infra.node_pool_id,
    kubectl_manifest.agent_sandbox_runtime_class[0].id,
  ]

  runtime_class_name    = local.agent_sandbox_runtime_class
  sandbox_node_selector = local.agent_sandbox_infra.node_labels
  sandbox_tolerations   = [local.agent_sandbox_toleration]

  # The AKS system pool (only_critical_addons_enabled) carries the
  # CriticalAddonsOnly taint. The controller runs 2 replicas with a hard
  # per-node spread, so the system pool autoscales to at least 2 nodes.
  controller_node_selector = { "worker-type" = "system" }
  controller_tolerations = [
    { key = "CriticalAddonsOnly", operator = "Exists", effect = "NoSchedule" },
  ]

  # A CiliumNetworkPolicy can open egress that the NetworkPolicy check cannot
  # see. CiliumClusterwideNetworkPolicy is cluster-scoped, so the namespaced
  # admission binding cannot scope it; the egress deny above covers it.
  denied_egress_policy_resources = [
    { api_group = "cilium.io", resource = "ciliumnetworkpolicies" },
  ]
}

locals {
  # Terraform sets only the values that follow from the infrastructure, layered
  # before reducto_extra_values_files so a deployment overlay can override
  # them. The application settings that turn the agent service on
  # (agentService enabled, provider keys, callers, env, profile) are that
  # overlay; see docs/install/azure.md, "Agent-service sandbox". The agent
  # service needs no storage access: the worker sends every input file in the
  # session request and gets the outputs back in the response.
  agent_sandbox_values = [for sandbox in module.agent_sandbox : yamlencode({
    agentService = {
      sandboxProviders = {
        k8sAgentSandbox = merge(sandbox.k8s_agent_sandbox_values, {
          enabled   = true
          warmPools = { pi = { size = var.agent_sandbox_warm_pool_size } }
          # Kata reserves the full memory limit per pod VM and gives it the CPU
          # limit as vCPUs: request = limit for both.
          resources = {
            requests = { cpu = var.agent_sandbox_cpu, memory = var.agent_sandbox_memory }
            limits   = { cpu = var.agent_sandbox_cpu, memory = var.agent_sandbox_memory }
          }
        })
      }
    }
  })]
}
