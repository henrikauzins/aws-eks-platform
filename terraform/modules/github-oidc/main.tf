# IAM role that a GitHub Actions workflow assumes through OIDC.
# No long-lived AWS keys are stored in GitHub: each job gets short-lived
# credentials, and the trust policy decides exactly which repo, branch,
# environment or event may assume the role.

data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

data "aws_iam_policy_document" "trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # e.g. "repo:henrikauzins@37082293/aws-eks-platform@1483219489:ref:refs/heads/main"
    #      "repo:henrikauzins@37082293/aws-eks-platform@1483219489:environment:dev"
    #      "repo:henrikauzins@37082293/aws-eks-platform@1483219489:pull_request"
    # (GitHub's immutable-ID subject format; older repos send owner/repo only.)
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = var.subjects
    }
  }
}

resource "aws_iam_role" "this" {
  name                 = var.role_name
  description          = var.description
  assume_role_policy   = data.aws_iam_policy_document.trust.json
  max_session_duration = var.max_session_duration
}

resource "aws_iam_role_policy_attachment" "managed" {
  for_each = toset(var.managed_policy_arns)

  role       = aws_iam_role.this.name
  policy_arn = each.value
}

resource "aws_iam_role_policy" "inline" {
  # Decided by a bool, not by `inline_policy_json != null`: the JSON often
  # references resources created in the same apply (e.g. the state bucket ARN),
  # and Terraform can't size `count` from a value it won't know until apply.
  count = var.create_inline_policy ? 1 : 0

  name   = "${var.role_name}-inline"
  role   = aws_iam_role.this.id
  policy = var.inline_policy_json
}
