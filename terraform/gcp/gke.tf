module "gke" {
  source  = "terraform-google-modules/kubernetes-engine/google//modules/private-cluster"
  version = "~> 38.0"

  # subnetwork is the subnet's name through the network module, so the cluster
  # waits for the subnet and its secondary ranges. A depends_on on the network
  # module would order it too, but it defers this module's zone lookup whenever
  # the subnet changes (the sandbox pod range), and the plan then re-rolls the
  # cluster's zones.
  project_id                  = var.project_id
  name                        = var.cluster_name
  kubernetes_version          = var.kubernetes_version
  regional                    = true
  region                      = var.region
  network                     = module.network.network_name
  subnetwork                  = module.network.subnets["${var.region}/${var.subnet_name}"].name
  ip_range_pods               = var.pods_cidr_name
  ip_range_services           = var.services_cidr_name
  create_service_account      = true
  enable_private_endpoint     = false
  enable_private_nodes        = true
  enable_intranode_visibility = true
  enable_shielded_nodes       = true
  default_max_pods_per_node   = 20
  remove_default_node_pool    = true
  deletion_protection         = var.deletion_protection

  # Dataplane V2 (Cilium) enforces NetworkPolicy, which the agent sandbox's
  # zero-egress deny-all relies on. GKE sets the datapath only at creation:
  # turning it on for an existing legacy-datapath cluster replaces the cluster.
  # Workload Identity (identity_namespace) and the GKE metadata server
  # (node_metadata) stay at the module defaults: enabled and GKE_METADATA.
  datapath_provider = var.enable_dataplane_v2 ? "ADVANCED_DATAPATH" : "DATAPATH_PROVIDER_UNSPECIFIED"

  node_pools = concat([
    {
      name               = "reducto-primary-node-pool"
      machine_type       = var.primary_machine_type
      min_count          = 1
      max_count          = 100
      local_ssd_count    = 1
      disk_size_gb       = 100
      disk_type          = "pd-ssd"
      auto_repair        = true
      auto_upgrade       = true
      preemptible        = false
      max_pods_per_node  = 20
      enable_secure_boot = true
    },
    {
      name               = "reducto-secondary-node-pool"
      machine_type       = var.secondary_machine_type
      min_count          = 1
      max_count          = 100
      local_ssd_count    = 1
      disk_size_gb       = 100
      disk_type          = "pd-ssd"
      auto_repair        = true
      auto_upgrade       = true
      preemptible        = false
      max_pods_per_node  = 20
      enable_secure_boot = true
    },
    {
      name               = "reducto-secondary-node-pool-preemptible"
      machine_type       = var.secondary_machine_type
      min_count          = 0
      max_count          = 100
      local_ssd_count    = 1
      disk_size_gb       = 100
      disk_type          = "pd-ssd"
      auto_repair        = true
      auto_upgrade       = true
      preemptible        = true
      max_pods_per_node  = 20
      enable_secure_boot = true
    },
    ],
    var.enable_gpu_node_pool ? [
      {
        name               = "reducto-gpu-node-pool"
        machine_type       = var.gpu_machine_type
        accelerator_count  = var.gpu_accelerator_count
        accelerator_type   = var.gpu_accelerator_type
        min_count          = 0
        max_count          = 10
        disk_size_gb       = 200
        disk_type          = "pd-ssd"
        auto_repair        = true
        auto_upgrade       = true
        preemptible        = false
        max_pods_per_node  = 20
        enable_secure_boot = true
      }
    ] : [],
    var.extra_node_pools,
  )

  node_pools_labels = var.enable_gpu_node_pool ? {
    reducto-gpu-node-pool = {
      "gpu_arch"               = var.gpu_arch
      "worker-type"            = "system-gpu"
      "nvidia.com/gpu.present" = "true"
    }
  } : {}

  node_pools_taints = var.enable_gpu_node_pool ? {
    reducto-gpu-node-pool = [
      {
        key    = "nvidia.com/gpu"
        value  = "Exists"
        effect = "NO_SCHEDULE"
      }
    ]
  } : {}

  # Keep the module's shared cluster tag, but omit its generated
  # `gke-<cluster>-<node-pool>` tag. Long yet valid cluster and pool names can
  # make that derived tag exceed GCE's 63-character limit.
  node_pools_tags = {
    default_values = [true, false]
  }

  master_authorized_networks = [
    for cidr in concat(var.control_plane_allowed_cidrs, [var.subnet_cidr, var.pods_cidr, var.services_cidr]) : {
      cidr_block   = cidr
      display_name = "control plane authorized networks"
    }
  ]
}
