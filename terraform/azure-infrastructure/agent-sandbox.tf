# Azure side of the on-prem agent-service sandbox (enable_agent_sandbox):
# a dedicated AKS Pod Sandboxing pool, where each sandbox pod runs in its own
# Kata VM with its own guest kernel. The Kubernetes side (Kata RuntimeClass,
# Cilium egress deny, terraform/shared/agent-sandbox, chart values) is in the
# platform stage; the cluster prerequisite (Azure CNI powered by Cilium,
# enable_cilium_dataplane) is in aks.tf.
#
# No new Azure identity and no storage access: the worker sends every input
# file in the session request and gets the outputs back in the response, so
# the agent service never talks to Blob Storage.

locals {
  # Label and taint match the hosted reducto-sandbox pool. Only pods that
  # tolerate the taint (the sandbox pods, through the RuntimeClass scheduling
  # block) and DaemonSets land on it.
  agent_sandbox_node_labels = { "node-type" = "reducto-sandbox" }
  agent_sandbox_node_taint  = { key = "reducto.ai/sandbox", value = "true", effect = "NoSchedule" }

  # Azure CNI Overlay only on request (cilium_pod_cidr); the default keeps
  # Azure CNI Node Subnet, which an existing cluster can reach in place.
  cilium_overlay = var.enable_cilium_dataplane && var.cilium_pod_cidr != null
}

# Pod Sandboxing requirements (Microsoft Learn, "Pod sandboxing with AKS"):
# workload runtime KataVmIsolation, Azure Linux, a generation 2 x86-64 VM size
# with nested virtualization, no FIPS and no Trusted Launch. The e2e run used a
# custom RuntimeClass on the kata handler (platform stage) and needed no
# `az aks update` reconcile after the pool was added.
resource "azurerm_kubernetes_cluster_node_pool" "sandbox" {
  count = var.enable_agent_sandbox ? 1 : 0

  name                  = "sandbox"
  kubernetes_cluster_id = azurerm_kubernetes_cluster.main.id
  vnet_subnet_id        = azurerm_subnet.aks.id
  mode                  = "User"
  os_type               = "Linux"
  os_sku                = "AzureLinux"
  workload_runtime      = "KataVmIsolation"
  priority              = "Regular"
  vm_size               = var.agent_sandbox_node_pool_vm_size
  os_disk_size_gb       = var.agent_sandbox_node_pool_os_disk_size_gb

  auto_scaling_enabled = true
  min_count            = var.agent_sandbox_node_pool_min_count
  max_count            = var.agent_sandbox_node_pool_max_count

  node_labels = local.agent_sandbox_node_labels
  node_taints = ["${local.agent_sandbox_node_taint.key}=${local.agent_sandbox_node_taint.value}:${local.agent_sandbox_node_taint.effect}"]

  temporary_name_for_rotation = "sandboxtmp"

  # AKS has no do-not-disrupt: an upgrade drains each node and ends the claimed
  # sessions on it. The surge node lets the warm pool refill before an old node
  # goes; upgrade this pool at low traffic.
  upgrade_settings {
    drain_timeout_in_minutes      = 60
    max_surge                     = "1"
    node_soak_duration_in_minutes = 0
  }

  lifecycle {
    # The cluster autoscaler owns the live count.
    ignore_changes = [node_count]

    precondition {
      condition     = var.enable_cilium_dataplane
      error_message = "enable_agent_sandbox needs enable_cilium_dataplane = true: the sandbox's zero-egress NetworkPolicy must be enforced on the path from a pod to its own node, which Azure NPM does not guarantee. On an existing cluster that is an in-place AKS data plane update that reimages every node pool and enforces no NetworkPolicy until it ends, and turning it off again replaces the cluster; run the documented az aks update first and read \"Agent-service sandbox\" in docs/install/azure.md before setting it."
    }
    precondition {
      condition     = var.agent_sandbox_node_pool_min_count <= var.agent_sandbox_node_pool_max_count
      error_message = "agent_sandbox_node_pool_min_count must be <= agent_sandbox_node_pool_max_count."
    }
    # Azure Arm64 sizes carry a "p" after the vCPU count (e.g. D4ps_v5).
    precondition {
      condition     = !can(regex("^Standard_[A-Za-z]+[0-9]+[a-z]*p[a-z]*_v[0-9]+$", var.agent_sandbox_node_pool_vm_size))
      error_message = "agent_sandbox_node_pool_vm_size ${var.agent_sandbox_node_pool_vm_size} looks like an Arm64 size; Pod Sandboxing needs a generation 2 x86-64 size with nested virtualization (e.g. Standard_D8s_v5)."
    }
    # The shared agent-sandbox module uses ValidatingAdmissionPolicy v1 (GA in 1.30).
    precondition {
      condition     = tonumber(split(".", azurerm_kubernetes_cluster.main.current_kubernetes_version)[1]) >= 30
      error_message = "The agent sandbox needs Kubernetes 1.30 or later (ValidatingAdmissionPolicy v1); the cluster runs ${azurerm_kubernetes_cluster.main.current_kubernetes_version}."
    }
  }
}
