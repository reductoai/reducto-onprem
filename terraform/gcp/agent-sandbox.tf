#
# On-prem agent-service sandbox (enable_agent_sandbox, off by default).
#
# The agent service runs each agent session in a kubernetes-sigs/agent-sandbox pod
# under gVisor, on a dedicated node pool, with no network egress at all
# (docs/reference/agent-sandbox.md). This file holds the GKE part:
#
#   - a GKE Sandbox (gVisor) node pool on its own pod range, with a
#     least-privilege node service account;
#   - a VPC firewall rule that denies the sandbox pod range to every VM in the
#     network (backstop for the NetworkPolicy deny-all);
#   - the cloud-neutral Kubernetes objects through ../shared/agent-sandbox
#     (controller + CRDs, sandbox namespace + deny-all, admission policies).
#
# Cluster prerequisites live in gke.tf: Dataplane V2 (enable_dataplane_v2,
# checked below), Workload Identity and Shielded Nodes (module defaults). The
# sandbox pod range is a secondary range of the primary subnet (network.tf).
#
# Nothing here needs storage access: the worker sends every input file in the
# session request and gets the outputs back in the response, so the agent
# service never talks to GCS. See docs/install/gcp.md, "Agent-service sandbox".

locals {
  agent_sandbox_node_labels = { "node-type" = "reducto-sandbox" }
  agent_sandbox_node_taint  = { key = "reducto.ai/sandbox", value = "true", effect = "NoSchedule" }

  # GKE Sandbox labels and taints each gVisor node with these itself. Its
  # built-in `gvisor` RuntimeClass does NOT add them to a pod (found on the
  # GKE e2e run), so the chart values carry both selectors and tolerations.
  gke_sandbox_label = { "sandbox.gke.io/runtime" = "gvisor" }
  gke_sandbox_taint = { key = "sandbox.gke.io/runtime", value = "gvisor", effect = "NoSchedule" }

  # The GKE default node scopes (`gcloud --scopes=gke-default`). IAM on the
  # dedicated service account is what bounds the node.
  agent_sandbox_node_oauth_scopes = [
    "https://www.googleapis.com/auth/devstorage.read_only",
    "https://www.googleapis.com/auth/logging.write",
    "https://www.googleapis.com/auth/monitoring",
    "https://www.googleapis.com/auth/service.management.readonly",
    "https://www.googleapis.com/auth/servicecontrol",
    "https://www.googleapis.com/auth/trace.append",
  ]

  # Must beat the GKE-managed gke-<cluster>-*-all allow rule (priority 1000),
  # which GKE widens to every pod range of the cluster.
  agent_sandbox_firewall_priority = 100

  # Per cluster, like the firewall names: a fixed name collides with a second
  # cluster in the same project.
  agent_sandbox_node_service_account_name = coalesce(
    var.agent_sandbox_node_service_account_name,
    "reducto-sandbox-${substr(sha1("${var.project_id}/${var.region}/${var.cluster_name}"), 0, 8)}",
  )

  # The chart's agentService values that follow from this root's resources.
  # The application settings (agentService.enabled, provider keys, callers,
  # rollout flags) are an operator values file; see docs/install/gcp.md.
  agent_sandbox_chart_values = var.enable_agent_sandbox ? yamlencode({
    agentService = {
      sandboxProviders = {
        k8sAgentSandbox = merge(module.agent_sandbox[0].k8s_agent_sandbox_values, {
          enabled = true
          warmPools = {
            pi = { size = var.agent_sandbox_warm_pool_size }
          }
        })
      }
    }
  }) : null
}

# Least-privilege node identity: not the cluster's shared node service account.
resource "google_service_account" "agent_sandbox_node" {
  count = var.enable_agent_sandbox ? 1 : 0

  project      = var.project_id
  account_id   = local.agent_sandbox_node_service_account_name
  display_name = "GKE ${var.cluster_name} agent sandbox nodes"

  depends_on = [google_project_service.services]
}

resource "google_project_iam_member" "agent_sandbox_node" {
  for_each = var.enable_agent_sandbox ? toset(concat(["roles/container.defaultNodeServiceAccount"], var.agent_sandbox_node_service_account_roles)) : toset([])

  project = var.project_id
  role    = each.value
  member  = google_service_account.agent_sandbox_node[0].member
}

# sandbox_config is GA only from google provider 7.x; this root pins 6.x, so
# the pool uses google-beta.
resource "google_container_node_pool" "agent_sandbox" {
  count    = var.enable_agent_sandbox ? 1 : 0
  provider = google-beta

  project  = var.project_id
  cluster  = module.gke.name
  location = module.gke.location
  name     = "reducto-sandbox"

  initial_node_count = var.agent_sandbox_min_node_count
  autoscaling {
    min_node_count = var.agent_sandbox_min_node_count
    max_node_count = var.agent_sandbox_max_node_count
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  # Surge one node and never take one away first. An upgrade still drains the
  # old nodes and ends the sessions on them, but capacity does not drop.
  upgrade_settings {
    strategy        = "SURGE"
    max_surge       = 1
    max_unavailable = 0
  }

  # The pool's own pod range, so the VPC firewall below can name sandbox pods
  # by source IP. Created on the subnet in network.tf.
  # Private nodes, like the cluster's other pools (gke.tf). A pool that sets
  # network_config without it gets nodes with external IPs.
  network_config {
    create_pod_range     = false
    pod_range            = var.agent_sandbox_pods_cidr_name
    enable_private_nodes = true
  }

  node_config {
    machine_type = var.agent_sandbox_machine_type
    image_type   = "COS_CONTAINERD"
    disk_size_gb = var.agent_sandbox_disk_size_gb
    disk_type    = var.agent_sandbox_disk_type

    service_account = google_service_account.agent_sandbox_node[0].email
    oauth_scopes    = local.agent_sandbox_node_oauth_scopes

    # GKE Sandbox: gVisor, the `gvisor` RuntimeClass, and the
    # sandbox.gke.io/runtime label and taint on every node.
    sandbox_config {
      sandbox_type = "gvisor"
    }

    labels = local.agent_sandbox_node_labels

    taint {
      key    = local.agent_sandbox_node_taint.key
      value  = local.agent_sandbox_node_taint.value
      effect = "NO_SCHEDULE"
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }

    # GKE metadata server: pods never see the node's credentials or kube-env.
    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    metadata = {
      "disable-legacy-endpoints" = "true"
    }

    kubelet_config {
      # No unauthenticated kubelet read-only port (10255).
      insecure_kubelet_readonly_port_enabled = "FALSE"
    }
  }

  lifecycle {
    # The autoscaler owns the node count after creation.
    ignore_changes = [initial_node_count]

    precondition {
      condition     = var.enable_dataplane_v2
      error_message = "enable_agent_sandbox requires enable_dataplane_v2 = true: the sandbox's zero-egress NetworkPolicy needs GKE Dataplane V2 to enforce it. GKE sets the datapath only at cluster creation, so on an existing cluster created without Dataplane V2 this REPLACES the cluster (deletion_protection blocks that apply). See docs/install/gcp.md, \"Agent-service sandbox\"."
    }

    precondition {
      condition     = var.agent_sandbox_max_node_count >= var.agent_sandbox_min_node_count
      error_message = "agent_sandbox_max_node_count must be >= agent_sandbox_min_node_count."
    }

    # ValidatingAdmissionPolicy v1 (the sandbox admission policies) is GA
    # from Kubernetes 1.30.
    precondition {
      condition     = try(tonumber(split(".", module.gke.master_version)[0]) > 1 || tonumber(split(".", module.gke.master_version)[1]) >= 30, true)
      error_message = "The agent sandbox needs a GKE control plane on Kubernetes 1.30 or later (ValidatingAdmissionPolicy v1)."
    }
  }

  # The firewall rules exist before the first sandbox node and outlive the last.
  depends_on = [
    google_project_iam_member.agent_sandbox_node,
    module.network,
    google_compute_firewall.agent_sandbox_pods_deny,
    google_compute_firewall.agent_sandbox_pool_dns_allow,
  ]
}

# VPC backstop for the sandbox pods' zero egress, independent of Kubernetes:
# deny every connection from the sandbox pod range to every VM in the network
# (other nodes' kubelets and NodePorts, pods on other nodes, any other VM).
# Firewall rules are stateful, so replies to connections the sandbox pods
# accept (agent-service -> sandboxd, kubelet probes) still pass. It does not
# see a pod's traffic to its OWN node; the NetworkPolicy deny-all (Dataplane
# V2) closes that path, and the install doc's node probe checks it.
resource "google_compute_firewall" "agent_sandbox_pods_deny" {
  count = var.enable_agent_sandbox ? 1 : 0

  project = var.project_id
  # <= 63 characters; the hash keeps two clusters in one network apart.
  name        = "reducto-sandbox-pods-deny-${substr(sha1("${var.project_id}/${var.region}/${var.cluster_name}"), 0, 8)}"
  network     = module.network.network_name
  description = "Deny all traffic from the Reducto agent sandbox pod range (${var.agent_sandbox_pods_cidr_name}) to any VM in the network. Managed by Terraform (terraform/gcp)."

  direction     = "INGRESS"
  priority      = local.agent_sandbox_firewall_priority
  source_ranges = [var.agent_sandbox_pods_cidr]
  # No target tags or service accounts: every VM in the network.

  deny {
    protocol = "all"
  }

  dynamic "log_config" {
    for_each = var.agent_sandbox_firewall_logging ? [1] : []
    content {
      metadata = "INCLUDE_ALL_METADATA"
    }
  }
}

# The sandbox pool's own DaemonSet pods (the GMP collector, a pod-network
# Datadog or OTel agent) also get an IP of the sandbox pod range, so the deny
# above cuts their DNS: kube-dns runs on other nodes, and their lookups time
# out. This rule, at a higher priority, lets the range reach port 53 in the
# cluster's main pod range (where the kube-dns pods are), and nothing else.
# The sandbox pods gain nothing while the NetworkPolicy deny-all holds: they
# have no DNS config and no egress. It only narrows the backstop: if the
# NetworkPolicy were gone, a sandbox pod could reach port 53 of pods on other
# nodes. Set agent_sandbox_allow_pool_dns = false to keep the full deny.
resource "google_compute_firewall" "agent_sandbox_pool_dns_allow" {
  count = var.enable_agent_sandbox && var.agent_sandbox_allow_pool_dns ? 1 : 0

  project     = var.project_id
  name        = "reducto-sandbox-pool-dns-${substr(sha1("${var.project_id}/${var.region}/${var.cluster_name}"), 0, 8)}"
  network     = module.network.network_name
  description = "Allow DNS from the Reducto agent sandbox pod range (${var.agent_sandbox_pods_cidr_name}) to the cluster pod range, for the sandbox pool's DaemonSet pods. Managed by Terraform (terraform/gcp)."

  direction          = "INGRESS"
  priority           = local.agent_sandbox_firewall_priority - 10
  source_ranges      = [var.agent_sandbox_pods_cidr]
  destination_ranges = [var.pods_cidr]

  allow {
    protocol = "udp"
    ports    = ["53"]
  }
  allow {
    protocol = "tcp"
    ports    = ["53"]
  }
}

# Controller + CRDs, sandbox namespace (restricted PSS) + zero-egress deny-all,
# admission policies. Ordered after the pool through cluster_ready, not
# depends_on (see the module README).
module "agent_sandbox" {
  source = "../shared/agent-sandbox"
  count  = var.enable_agent_sandbox ? 1 : 0

  cluster_ready = google_container_node_pool.agent_sandbox[0].id

  # Provided by GKE Sandbox; not created here.
  runtime_class_name = "gvisor"
  sandbox_namespace  = var.agent_sandbox_namespace

  sandbox_node_selector = merge(local.agent_sandbox_node_labels, local.gke_sandbox_label)
  sandbox_tolerations = [
    local.agent_sandbox_node_taint,
    local.gke_sandbox_taint,
  ]

  # GKE FQDN network policies can open egress that the namespaced
  # NetworkPolicy check cannot see.
  denied_egress_policy_resources = [
    { api_group = "networking.gke.io", resource = "fqdnnetworkpolicies" },
  ]

  # The always-on primary pool (min 1 node).
  controller_node_selector = {
    "cloud.google.com/gke-nodepool" = "reducto-primary-node-pool"
  }
}
