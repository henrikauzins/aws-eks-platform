# Layer 1 of 2 for the dev environment: AWS infrastructure.
#   network -> EKS cluster (+ access for CI roles and you)
# (The cost budget lives in ../../../bootstrap so that destroying this stack
# doesn't delete it.)
# Layer 2 (../platform) installs everything that runs *inside* the cluster.
# They are split because Kubernetes/Helm providers can't be configured from
# a cluster that the same plan is still creating.

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Bucket is passed at init: terraform init -backend-config="bucket=<state bucket>"
  backend "s3" {
    key          = "dev/cluster.tfstate"
    region       = "eu-west-2"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = local.tags
  }
}

data "aws_caller_identity" "current" {}

locals {
  name = "${var.project}-${var.environment}"
  tags = {
    Project     = var.project
    Environment = var.environment
    ManagedBy   = "terraform"
    Repository  = "github.com/${var.github_owner}/${var.github_repo}"
    CostCentre  = "personal-lab"
  }
  account_id = data.aws_caller_identity.current.account_id
}

module "network" {
  source = "../../../modules/network"

  name               = local.name
  cidr_block         = var.vpc_cidr
  az_count           = 3
  single_nat_gateway = true
}

module "eks" {
  source = "../../../modules/eks"

  name               = local.name
  kubernetes_version = var.kubernetes_version
  subnet_ids         = module.network.private_subnet_ids

  cluster_admin_arns = concat(
    ["arn:aws:iam::${local.account_id}:role/${var.project}-gha-terraform-apply"],
    var.extra_admin_arns,
  )
  cluster_viewer_arns = [
    "arn:aws:iam::${local.account_id}:role/${var.project}-gha-terraform-plan",
  ]

  node_instance_types = var.node_instance_types
  node_capacity_type  = var.node_capacity_type
}
