output "namespace" {
  description = "Datadog namespace (empty when disabled)."
  value       = var.enabled ? var.namespace : ""
}

output "otel_env_vars" {
  description = "env-var map to pass to the Reducto release so it exports OTel traces to the Datadog agent."
  value = var.enabled ? {
    OTEL_EXPORTER_OTLP_ENDPOINT = "http://datadog.${var.namespace}.svc.cluster.local:4318"
  } : {}
}
