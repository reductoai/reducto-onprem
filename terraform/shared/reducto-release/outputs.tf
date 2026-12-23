output "namespace" {
  description = "The namespace Reducto was installed into."
  value       = kubectl_manifest.namespace.name
}

output "release_name" {
  description = "The Helm release name."
  value       = helm_release.reducto.name
}

output "release_version" {
  description = "The version of the Reducto chart that was installed."
  value       = helm_release.reducto.version
}
