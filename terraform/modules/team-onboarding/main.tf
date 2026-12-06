# "Paved road" onboarding: one module call gives a team everything it needs
# to ship a service onto the shared cluster, with guard-rails built in.
#
#   AWS side                              Kubernetes side
#   --------                              ---------------
#   ECR repository                        Namespace (Pod Security "restricted")
#   GitHub OIDC deploy role               ResourceQuota + LimitRange
#   EKS access entry -> k8s group         Default-deny ingress NetworkPolicy
#   Secrets Manager secret                RBAC: group -> "edit" in its namespace only
#   Secrets role (team prefix only)       ClusterSecretStore usable only from its namespace

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

data "aws_eks_cluster" "this" {
  name = var.cluster_name
}

locals {
  deployers_group = "${var.team}-deployers"
  secret_prefix   = "${var.environment}/${var.team}/"
  labels = {
    "platform.hello/team"          = var.team
    "app.kubernetes.io/managed-by" = "terraform"
  }
}

# ---------------------------------------------------------------------------
# Image repository + CI deploy role
# ---------------------------------------------------------------------------

module "ecr" {
  source = "../ecr"
  name   = var.team
}

data "aws_iam_policy_document" "deploy" {
  statement {
    sid       = "EcrLogin"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "PushToOwnRepoOnly"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:DescribeImages",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
    resources = [module.ecr.repository_arn]
  }

  statement {
    sid       = "UseRepoKey"
    actions   = ["kms:Encrypt", "kms:Decrypt", "kms:GenerateDataKey"]
    resources = [module.ecr.kms_key_arn]
  }

  statement {
    sid       = "GetKubeconfig"
    actions   = ["eks:DescribeCluster"]
    resources = [data.aws_eks_cluster.this.arn]
  }
}

module "deploy_role" {
  source = "../github-oidc"

  role_name            = "${var.cluster_name}-${var.team}-deploy"
  description          = "Deploys team ${var.team} to namespace ${var.team} on ${var.cluster_name}"
  subjects             = var.github_subjects
  create_inline_policy = true
  inline_policy_json   = data.aws_iam_policy_document.deploy.json
}

resource "aws_eks_access_entry" "deployers" {
  cluster_name      = var.cluster_name
  principal_arn     = module.deploy_role.role_arn
  kubernetes_groups = [local.deployers_group]
}

# ---------------------------------------------------------------------------
# Namespace and guard-rails
# ---------------------------------------------------------------------------

resource "kubernetes_namespace_v1" "this" {
  metadata {
    name = var.team
    labels = merge(local.labels, {
      "pod-security.kubernetes.io/enforce" = "restricted"
      "pod-security.kubernetes.io/audit"   = "restricted"
      "pod-security.kubernetes.io/warn"    = "restricted"
    })
  }
}

resource "kubernetes_resource_quota_v1" "this" {
  metadata {
    name      = "team-quota"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }

  spec {
    hard = {
      "requests.cpu"           = var.quota.requests_cpu
      "requests.memory"        = var.quota.requests_memory
      "limits.cpu"             = var.quota.limits_cpu
      "limits.memory"          = var.quota.limits_memory
      "pods"                   = var.quota.pods
      "services.loadbalancers" = var.quota.load_balancers
    }
  }
}

resource "kubernetes_limit_range_v1" "this" {
  metadata {
    name      = "container-defaults"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }

  spec {
    limit {
      type = "Container"
      default = {
        cpu    = "200m"
        memory = "256Mi"
      }
      default_request = {
        cpu    = "50m"
        memory = "64Mi"
      }
    }
  }
}

resource "kubernetes_network_policy_v1" "default_deny_ingress" {
  metadata {
    name      = "default-deny-ingress"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }

  spec {
    pod_selector {}
    policy_types = ["Ingress"]
  }
}

# ---------------------------------------------------------------------------
# RBAC: the deploy role can manage its own namespace and nothing else
# ---------------------------------------------------------------------------

resource "kubernetes_role_binding_v1" "deployers_edit" {
  metadata {
    name      = "${local.deployers_group}-edit"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = "edit"
  }

  subject {
    kind      = "Group"
    name      = local.deployers_group
    api_group = "rbac.authorization.k8s.io"
  }
}

# The built-in "edit" role doesn't cover platform CRDs, so grant those explicitly.
resource "kubernetes_role_v1" "platform_extras" {
  metadata {
    name      = "platform-extras"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }

  rule {
    api_groups = ["monitoring.coreos.com"]
    resources  = ["servicemonitors", "podmonitors", "prometheusrules"]
    verbs      = ["get", "list", "watch", "create", "update", "patch", "delete"]
  }

  rule {
    api_groups = ["external-secrets.io"]
    resources  = ["externalsecrets"]
    verbs      = ["get", "list", "watch", "create", "update", "patch", "delete"]
  }
}

resource "kubernetes_role_binding_v1" "deployers_extras" {
  metadata {
    name      = "${local.deployers_group}-platform-extras"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = kubernetes_role_v1.platform_extras.metadata[0].name
  }

  subject {
    kind      = "Group"
    name      = local.deployers_group
    api_group = "rbac.authorization.k8s.io"
  }
}

# ---------------------------------------------------------------------------
# Secrets: Secrets Manager -> External Secrets Operator -> Kubernetes Secret
# ---------------------------------------------------------------------------

resource "aws_secretsmanager_secret" "config" {
  #checkov:skip=CKV2_AWS_57:Rotation does not apply to static app config in a demo service
  #checkov:skip=CKV_AWS_149:The AWS-managed key is acceptable for dev app config
  name                    = "${local.secret_prefix}config"
  description             = "Runtime config for team ${var.team}"
  recovery_window_in_days = 0 # dev: allow immediate re-create after destroy
}

resource "aws_secretsmanager_secret_version" "config" {
  secret_id     = aws_secretsmanager_secret.config.id
  secret_string = jsonencode(var.initial_config)

  lifecycle {
    # Seeded once by Terraform; after that the team owns the value.
    ignore_changes = [secret_string]
  }
}

# Role the External Secrets controller assumes when it serves THIS team.
data "aws_iam_policy_document" "secrets_trust" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "AWS"
      identifiers = [var.external_secrets_role_arn]
    }
  }
}

data "aws_iam_policy_document" "secrets_read" {
  statement {
    actions = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = [
      "arn:aws:secretsmanager:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:secret:${local.secret_prefix}*",
    ]
  }
}

resource "aws_iam_role" "secrets" {
  name               = "${var.cluster_name}-${var.team}-secrets"
  assume_role_policy = data.aws_iam_policy_document.secrets_trust.json
}

resource "aws_iam_role_policy" "secrets" {
  name   = "read-team-secrets"
  role   = aws_iam_role.secrets.id
  policy = data.aws_iam_policy_document.secrets_read.json
}

# Installed through Helm so it can be created before Terraform knows the CRD exists.
resource "helm_release" "secret_store" {
  name      = "${var.team}-secret-store"
  namespace = kubernetes_namespace_v1.this.metadata[0].name
  chart     = var.secret_store_chart_path

  values = [yamlencode({
    name      = "${var.team}-secrets"
    namespace = var.team
    region    = data.aws_region.current.region
    roleArn   = aws_iam_role.secrets.arn
  })]
}
