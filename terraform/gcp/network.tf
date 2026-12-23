module "network" {
  source  = "terraform-google-modules/network/google"
  version = ">= 7.5"

  project_id   = var.project_id
  network_name = var.network_name

  bgp_best_path_selection_mode = "STANDARD"

  subnets = [
    {
      subnet_name           = var.subnet_name
      subnet_ip             = var.subnet_cidr
      subnet_region         = var.region
      subnet_private_access = true
    },
    {
      subnet_name   = var.regional_proxy_subnet_name
      subnet_ip     = var.regional_proxy_subnet_cidr
      subnet_region = var.region
      role          = "ACTIVE"
      purpose       = "REGIONAL_MANAGED_PROXY"
    },
  ]

  secondary_ranges = {
    (var.subnet_name) = concat(
      [
        {
          range_name    = var.pods_cidr_name
          ip_cidr_range = var.pods_cidr
        },
        {
          range_name    = var.services_cidr_name
          ip_cidr_range = var.services_cidr
        },
      ],
      # Appended last so turning the agent sandbox on adds a range in place.
      # The sandbox pool's pods use only this range (agent-sandbox.tf).
      # agent_sandbox_keep_pods_range holds it while the sandbox is turned
      # off: Terraform cannot order the removal of the range after the pool
      # that uses it (the Kubernetes providers depend on the cluster, which
      # depends on this subnet), and GCP refuses to drop a range in use.
      var.enable_agent_sandbox || var.agent_sandbox_keep_pods_range ? [
        {
          range_name    = var.agent_sandbox_pods_cidr_name
          ip_cidr_range = var.agent_sandbox_pods_cidr
        },
      ] : [],
    )
  }

  depends_on = [google_project_service.services]
}

resource "google_compute_router" "router" {
  project = var.project_id
  name    = var.router_name
  network = module.network.network_name
  region  = var.region
}

module "cloud_nat" {
  source                             = "terraform-google-modules/cloud-nat/google"
  version                            = "~> 5.0"
  project_id                         = var.project_id
  region                             = var.region
  router                             = google_compute_router.router.name
  name                               = "reducto-nat"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"
}

module "private_service_access" {
  source  = "terraform-google-modules/sql-db/google//modules/private_service_access"
  version = "~> 26.1"

  project_id = var.project_id
  # The network name orders this after the VPC. No depends_on on the network
  # module: it defers this module's network lookup whenever the subnet changes
  # (the sandbox pod range), and the plan then replaces the peering range and
  # the service networking connection under Cloud SQL.
  vpc_network = module.network.network_name
}
