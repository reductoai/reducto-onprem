variable "subscription_id" {
  type = string
}

variable "cluster_endpoint_public_access_cidrs" {
  type    = list(string)
  default = ["203.0.113.10/32"]
}
