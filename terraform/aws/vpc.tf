data "aws_availability_zones" "available" {}

locals {
  azs                   = slice(data.aws_availability_zones.available.names, 0, 3)
  private_subnets_cidrs = length(var.private_subnets) != 0 ? var.private_subnets : [for k, v in local.azs : cidrsubnet(var.vpc_cidr, 2, k)]
  public_subnets_cidrs  = length(var.public_subnets) != 0 ? var.public_subnets : [for k, v in local.azs : cidrsubnet(cidrsubnet(var.vpc_cidr, 2, 3), 2, k)]
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.6.0"

  name = "${var.cluster_name}-vpc"
  cidr = var.vpc_cidr

  azs             = local.azs
  private_subnets = local.private_subnets_cidrs
  public_subnets  = local.public_subnets_cidrs

  enable_nat_gateway     = true
  single_nat_gateway     = false
  one_nat_gateway_per_az = true

  enable_dns_hostnames = true
  enable_dns_support   = true

  public_subnet_tags = {
    "kubernetes.io/cluster/${var.cluster_name}" = "shared"
    "kubernetes.io/role/elb"                    = 1
  }

  private_subnet_tags = {
    "kubernetes.io/cluster/${var.cluster_name}"  = "shared"
    "kubernetes.io/role/internal-elb"            = 1
    "karpenter.sh/discovery"                     = var.cluster_name
    "karpenter.sh/discovery/${var.cluster_name}" = "shared"
  }
}

resource "aws_db_subnet_group" "default" {
  name       = var.cluster_name
  subnet_ids = module.vpc.private_subnets
}
