# The sandbox namespace and its zero-egress deny-all.
#
# Split of ownership (same as hosted, 2026-10-19):
#   - Terraform (here): the namespace, its PSS labels, and `deny-all` — every
#     pod, Ingress + Egress, no rules. No DNS, no metadata server, nothing.
#   - The Reducto chart: the only allow (`<release>-agent-sandbox-ingress`:
#     ingress to sandboxd 8080/9090 from the agent-service pods), the agent-
#     service Role/RoleBinding, SandboxTemplate/SandboxWarmPool, and the token
#     digest Secret. Install the chart with
#     agentService.sandboxProviders.k8sAgentSandbox.networkPolicy.createDenyAll=false
#     (the k8s_agent_sandbox_values output sets it).
#
# The agent service refuses to start unless a policy here denies all egress of
# every pod and no policy has an egress rule; the admission policy
# agent-sandbox-namespace-no-egress (admission.tf) refuses such a policy up
# front. The deny-all is only as good as the cluster's NetworkPolicy
# enforcement: the cloud root must check that the CNI enforces it, including
# the path from a pod to its own node.

# apply_only, here and on the deny-all and the admission policies
# (admission.tf): a `terraform destroy` of this module, or turning the sandbox
# off in a cloud root, leaves the namespace (and whatever the chart put in it)
# in place. The isolation stays with it, so sandbox pods still running then
# (warm-pool pods, when the chart was not uninstalled first) keep zero egress.
resource "kubectl_manifest" "sandbox_namespace" {
  yaml_body = yamlencode({
    apiVersion = "v1"
    kind       = "Namespace"
    metadata = {
      name   = var.sandbox_namespace
      labels = local.pss_restricted_labels
    }
  })

  server_side_apply = true
  force_conflicts   = true
  apply_only        = true

  depends_on = [terraform_data.cluster_ready]
}

resource "kubectl_manifest" "sandbox_deny_all" {
  yaml_body = yamlencode({
    apiVersion = "networking.k8s.io/v1"
    kind       = "NetworkPolicy"
    metadata = {
      name      = local.deny_all_name
      namespace = var.sandbox_namespace
    }
    spec = {
      podSelector = {}
      policyTypes = ["Ingress", "Egress"]
      # Explicitly empty, so a re-apply owns both lists and removes a rule that someone added.
      ingress = []
      egress  = []
    }
  })

  server_side_apply = true
  # A re-apply takes back a field that someone else changed (policyTypes), instead of failing on the conflict.
  force_conflicts = true
  wait            = true
  apply_only      = true
  depends_on      = [kubectl_manifest.sandbox_namespace]
}
