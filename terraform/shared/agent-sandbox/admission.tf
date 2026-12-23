# Native ValidatingAdmissionPolicies for the sandbox namespace (see the
# template header for the rules and why VAP, not Kyverno). The controller's own
# backstop (restrict-controller-pod-create) is in controller.tf.

locals {
  # Every label of the sandbox pool must be selected. Keys and values are
  # validated label syntax (variables.tf), so they cannot break out of the CEL
  # single-quoted literals.
  sandbox_node_selector_expression = join(" && ", concat(
    ["has(object.spec.nodeSelector)"],
    [
      for k, v in var.sandbox_node_selector :
      "'${k}' in object.spec.nodeSelector && object.spec.nodeSelector['${k}'] == '${v}'"
    ],
  ))
  sandbox_node_selector_text = join(", ", [for k, v in var.sandbox_node_selector : "${k}: ${v}"])
}

data "kubectl_file_documents" "sandbox_admission" {
  content = templatefile("${path.module}/manifests/admission/sandbox-admission.yaml.tftpl", {
    sandbox_namespace              = var.sandbox_namespace
    runtime_class_name             = var.runtime_class_name
    node_selector_expression       = local.sandbox_node_selector_expression
    node_selector_text             = local.sandbox_node_selector_text
    denied_egress_policy_resources = var.denied_egress_policy_resources
    deny_all_name                  = local.deny_all_name
  })
}

resource "kubectl_manifest" "sandbox_admission" {
  for_each = data.kubectl_file_documents.sandbox_admission.manifests

  yaml_body         = each.value
  server_side_apply = true
  # A re-apply takes back a field that someone else changed (failurePolicy, a validation), instead of failing on the conflict.
  force_conflicts = true
  wait            = true
  # Outlives a destroy, like the namespace and its deny-all (namespace.tf): a
  # sandbox pod left running must not lose its isolation rules.
  apply_only = true

  # The SandboxTemplate rule names the extensions CRD group; apply after it so
  # the API server can type-check the expression against the schema.
  depends_on = [kubectl_manifest.extensions, kubectl_manifest.sandbox_deny_all]
}
