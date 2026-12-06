# Bootstrap: run ONCE from your laptop with admin credentials.
# Creates what every other root depends on:
#   - the S3 bucket that holds Terraform state (with native S3 locking)
#   - the GitHub OIDC identity provider
#   - the two CI roles: a read-only "plan" role for pull requests and an
#     "apply" role that only the protected `dev` GitHub Environment can use
#
# State for this root stays local (bootstrap.tfstate is git-ignored). Keep it safe
# or re-import if you lose it; nothing else depends on it after the first run.

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = var.project
      ManagedBy = "terraform"
      Stack     = "bootstrap"
    }
  }
}

data "aws_caller_identity" "current" {}

locals {
  state_bucket = "${var.project}-tfstate-${data.aws_caller_identity.current.account_id}"
  # Form GitHub uses in the OIDC `sub` claim (see github_owner_id).
  oidc_repo = "${var.github_owner}@${var.github_owner_id}/${var.github_repo}@${var.github_repo_id}"
}

# ---------------------------------------------------------------------------
# Terraform state bucket
# ---------------------------------------------------------------------------

resource "aws_s3_bucket" "state" {
  #checkov:skip=CKV_AWS_144:Cross-region replication is not worth the cost for a single-person dev state bucket
  #checkov:skip=CKV_AWS_18:Access logging for the state bucket is out of scope for this project
  #checkov:skip=CKV2_AWS_62:Event notifications are not needed on the state bucket
  bucket = local.state_bucket

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Explicit key policy: the account (and therefore IAM policies) controls the key.
# Without this AWS applies the same default, but implicitly.
data "aws_iam_policy_document" "state_key" {
  #checkov:skip=CKV_AWS_111:Key policy - "*" means this key only, and it delegates control to IAM in this account
  #checkov:skip=CKV_AWS_356:Key policy - "*" means this key only
  #checkov:skip=CKV_AWS_109:Key policy - standard root-account statement that enables IAM policies
  statement {
    sid       = "EnableIamPolicies"
    actions   = ["kms:*"]
    resources = ["*"]
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
  }
}

resource "aws_kms_key" "state" {
  description             = "Encrypts the Terraform state bucket"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  policy                  = data.aws_iam_policy_document.state_key.json
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.state.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket = aws_s3_bucket.state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    id     = "expire-old-state-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# ---------------------------------------------------------------------------
# GitHub OIDC provider + CI roles
# ---------------------------------------------------------------------------

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
  # AWS no longer validates thumbprints for GitHub's OIDC endpoint, but the
  # argument is still accepted; the module data source looks the provider up by URL.
}

data "aws_iam_policy_document" "state_access" {
  statement {
    sid       = "ListStateBucket"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.state.arn]
  }

  statement {
    sid       = "ReadWriteStateAndLocks"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.state.arn}/*"]
  }

  # Terraform refreshes aws_secretsmanager_secret_version during plan, which
  # needs GetSecretValue. Scoped to the environment secret paths only.
  statement {
    sid       = "RefreshSeededAppSecrets"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = ["arn:aws:secretsmanager:${var.region}:${data.aws_caller_identity.current.account_id}:secret:dev/*"]
  }

  statement {
    sid       = "UseStateKey"
    actions   = ["kms:Decrypt", "kms:Encrypt", "kms:GenerateDataKey"]
    resources = [aws_kms_key.state.arn]
  }
}

# Pull requests: read-only. Can run `terraform plan` (which writes a lock file)
# but cannot change any infrastructure.
module "plan_role" {
  source = "../modules/github-oidc"

  role_name            = "${var.project}-gha-terraform-plan"
  description          = "Terraform plan on pull requests (read-only)"
  subjects             = ["repo:${local.oidc_repo}:pull_request"]
  managed_policy_arns  = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
  create_inline_policy = true
  inline_policy_json   = data.aws_iam_policy_document.state_access.json

  depends_on = [aws_iam_openid_connect_provider.github]
}

# Merges to main: full apply, but only from jobs running in the `dev`
# GitHub Environment, which requires a manual approval.
# AdministratorAccess is deliberate: this role builds VPCs, EKS, IAM and KMS.
# The guard is the trust policy (only the approval-gated `dev` environment).
module "apply_role" {
  #checkov:skip=CKV_AWS_274:Deliberate - the apply role builds VPC, EKS, IAM and KMS; it is gated by the approval-protected dev environment
  source = "../modules/github-oidc"

  role_name            = "${var.project}-gha-terraform-apply"
  description          = "Terraform apply from the protected dev environment"
  subjects             = ["repo:${local.oidc_repo}:environment:dev"]
  managed_policy_arns  = ["arn:aws:iam::aws:policy/AdministratorAccess"]
  max_session_duration = 7200

  depends_on = [aws_iam_openid_connect_provider.github]
}
