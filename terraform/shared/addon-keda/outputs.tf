output "namespace" {
  description = "KEDA namespace (empty when disabled)."
  value       = var.enabled ? var.namespace : ""
}
