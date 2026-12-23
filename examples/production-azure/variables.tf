variable "subscription_id" { type = string }
variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "private_dns_zone_name" { type = string }
variable "kubernetes_version" { type = string }
variable "cluster_endpoint_public_access_cidrs" { type = list(string) }
