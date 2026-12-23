locals {
  cluster_name       = "${var.name}-aks"
  azure_compact_name = replace(var.name, "-", "")
  # Linux node-pool names must start with a letter and contain only lowercase
  # alphanumerics. Preserve today's names for existing letter-prefixed,
  # hyphen-free deployments while making every otherwise-valid prefix safe.
  reducto_node_pool_name = substr(
    "${can(regex("^[a-z]", local.azure_compact_name)) ? "" : "r"}${local.azure_compact_name}reducto",
    0,
    12,
  )
}

resource "azurerm_kubernetes_cluster" "main" {
  name                = local.cluster_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  dns_prefix          = local.cluster_name
  kubernetes_version  = var.kubernetes_version
  sku_tier            = "Standard"

  role_based_access_control_enabled = true
  local_account_disabled            = false
  private_cluster_enabled           = false
  automatic_upgrade_channel         = var.kubernetes_version == null ? "stable" : "patch"
  node_os_upgrade_channel           = "NodeImage"

  identity {
    type = "SystemAssigned"
  }

  api_server_access_profile {
    authorized_ip_ranges = concat([var.address_space], var.cluster_endpoint_public_access_cidrs)
  }

  auto_scaler_profile {
    scale_down_delay_after_add = "15m"
    max_unready_nodes          = 10
    max_unready_percentage     = 60
    new_pod_scale_up_delay     = "0s"
    scan_interval              = "5s"
  }

  web_app_routing {
    dns_zone_ids = [azurerm_private_dns_zone.reducto.id]
  }

  # Fresh and steady-state deployments omit the AKS-managed KEDA profile. A
  # legacy migration temporarily sets this to false before the platform root's
  # pinned Helm release takes ownership, then resets it to null.
  dynamic "workload_autoscaler_profile" {
    for_each = var.aks_builtin_keda_enabled == null ? [] : [var.aks_builtin_keda_enabled]

    content {
      keda_enabled = workload_autoscaler_profile.value
    }
  }

  default_node_pool {
    name                         = "default"
    vm_size                      = var.default_node_pool_vm_size
    vnet_subnet_id               = azurerm_subnet.aks.id
    auto_scaling_enabled         = true
    min_count                    = var.default_node_pool_min_count
    max_count                    = var.default_node_pool_max_count
    only_critical_addons_enabled = var.default_node_pool_only_critical_addons
    # Changing only_critical_addons_enabled on an existing pool makes AKS
    # rotate it through a temporary pool; azurerm fails the update without one.
    temporary_name_for_rotation = "defaulttmp"

    node_labels = {
      "worker-type" = "system"
    }

    upgrade_settings {
      drain_timeout_in_minutes      = 30
      max_surge                     = "50%"
      node_soak_duration_in_minutes = 0
    }
  }

  # enable_cilium_dataplane: Azure CNI powered by Cilium, which enforces the
  # agent sandbox's zero-egress NetworkPolicy on the path from a pod to its own
  # node; Azure NPM does not guarantee that. It is a separate flag from
  # enable_agent_sandbox on purpose: on an existing cluster it is an in-place
  # data plane update that reimages every node pool, and turning it off again
  # replaces the cluster, so disabling the sandbox must never revert it.
  #
  # The IP mode stays Azure CNI Node Subnet, as on every cluster this root
  # built before: AKS changes only the data plane in place. It refuses the
  # move to Overlay while a network policy engine is on, and it cannot change
  # the IP mode and the data plane in one update. cilium_pod_cidr opts a fresh
  # cluster into Overlay. See docs/install/azure.md, "Agent-service sandbox".
  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = local.cilium_overlay ? "overlay" : null
    network_data_plane  = var.enable_cilium_dataplane ? "cilium" : "azure"
    network_policy      = var.enable_cilium_dataplane ? "cilium" : "azure"
    pod_cidr            = local.cilium_overlay ? var.cilium_pod_cidr : null
  }
}

resource "azurerm_kubernetes_cluster_node_pool" "reducto" {
  name                  = local.reducto_node_pool_name
  kubernetes_cluster_id = azurerm_kubernetes_cluster.main.id
  vnet_subnet_id        = azurerm_subnet.aks.id
  auto_scaling_enabled  = true
  min_count             = var.reducto_node_pool_min_count
  max_count             = var.reducto_node_pool_max_count
  os_disk_size_gb       = 200
  os_sku                = "Ubuntu"
  os_type               = "Linux"
  priority              = "Regular"
  vm_size               = var.reducto_node_pool_vm_size

  node_labels = {
    "worker-type" = "reducto"
  }

  temporary_name_for_rotation = "reductonp"

  upgrade_settings {
    drain_timeout_in_minutes      = 30
    max_surge                     = "50%"
    node_soak_duration_in_minutes = 0
  }
}
