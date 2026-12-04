# Container image repository.
#   - immutable tags: an image tag (the git SHA) can never be overwritten
#   - scan on push for OS/package CVEs (CI also runs Trivy before pushing)
#   - KMS encryption
#   - lifecycle policy so old images don't pile up storage cost

data "aws_caller_identity" "current" {}

# Explicit key policy: the account (and therefore IAM policies) controls the key.
# Without this AWS applies the same default, but implicitly.
data "aws_iam_policy_document" "key" {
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

resource "aws_kms_key" "this" {
  description             = "Encrypts images in ECR repository ${var.name}"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  policy                  = data.aws_iam_policy_document.key.json
}

resource "aws_ecr_repository" "this" {
  name                 = var.name
  image_tag_mutability = "IMMUTABLE"
  force_delete         = var.force_delete

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "KMS"
    kms_key         = aws_kms_key.this.arn
  }
}

resource "aws_ecr_lifecycle_policy" "this" {
  repository = aws_ecr_repository.this.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Expire untagged images after 7 days"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 7
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 2
        description  = "Keep the most recent ${var.keep_images} images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = var.keep_images
        }
        action = { type = "expire" }
      },
    ]
  })
}
