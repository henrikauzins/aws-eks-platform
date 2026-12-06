# Layer 2 of 2 for the dev environment: what runs inside the cluster.
#   - External Secrets Operator (Pod Identity, no static keys)
#   - kube-prometheus-stack (Prometheus, Alertmanager, Grafana)
#   - team onboarding for the "hello" service
# Apply ../cluster first.

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.36"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.17"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  backend "s3" {
    key          = "dev/platform.tfstate"
    region       = "eu-west-2"
    encrypt      = true
    use_lockfile = true
  }
}

locals {
  cluster_name = "${var.project}-${var.environment}"
  tags = {
    Project     = var.project
    Environment = var.environment
    ManagedBy   = "terraform"
    Repository  = "github.com/${var.github_owner}/${var.github_repo}"
    CostCentre  = "personal-lab"
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = local.tags
  }
}

data "aws_caller_identity" "current" {}

data "aws_eks_cluster" "this" {
  name = local.cluster_name
}

# Short-lived tokens via the AWS CLI, so nothing is written to a kubeconfig.
provider "kubernetes" {
  host                   = data.aws_eks_cluster.this.endpoint
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.this.certificate_authority[0].data)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", local.cluster_name, "--region", var.region]
  }
}

provider "helm" {
  kubernetes {
    host                   = data.aws_eks_cluster.this.endpoint
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.this.certificate_authority[0].data)

    exec {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", local.cluster_name, "--region", var.region]
    }
  }
}

# ---------------------------------------------------------------------------
# External Secrets Operator
# ---------------------------------------------------------------------------

data "aws_iam_policy_document" "pod_identity_trust" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "external_secrets" {
  name               = "${local.cluster_name}-external-secrets"
  assume_role_policy = data.aws_iam_policy_document.pod_identity_trust.json
}

# The controller itself reads nothing. It can only step into per-team roles,
# and each of those can only read that team's secret prefix.
data "aws_iam_policy_document" "external_secrets" {
  statement {
    actions   = ["sts:AssumeRole", "sts:TagSession"]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${local.cluster_name}-*-secrets"]
  }
}

resource "aws_iam_role_policy" "external_secrets" {
  name   = "assume-team-secret-roles"
  role   = aws_iam_role.external_secrets.id
  policy = data.aws_iam_policy_document.external_secrets.json
}

resource "aws_eks_pod_identity_association" "external_secrets" {
  cluster_name    = local.cluster_name
  namespace       = "external-secrets"
  service_account = "external-secrets"
  role_arn        = aws_iam_role.external_secrets.arn
}

resource "helm_release" "external_secrets" {
  name             = "external-secrets"
  namespace        = "external-secrets"
  create_namespace = true
  repository       = "https://charts.external-secrets.io"
  chart            = "external-secrets"
  version          = var.external_secrets_chart_version

  values = [yamlencode({
    installCRDs = true
    serviceAccount = {
      name = "external-secrets"
    }
    resources = {
      requests = { cpu = "10m", memory = "64Mi" }
    }
  })]

  depends_on = [aws_eks_pod_identity_association.external_secrets]
}

# ---------------------------------------------------------------------------
# Observability: Prometheus + Alertmanager + Grafana
# ---------------------------------------------------------------------------

resource "random_password" "grafana_admin" {
  length  = 24
  special = false
}

resource "helm_release" "kube_prometheus_stack" {
  name             = "kube-prometheus-stack"
  namespace        = "monitoring"
  create_namespace = true
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = var.kube_prometheus_stack_chart_version
  timeout          = 900

  values = [yamlencode({
    # EKS manages the control plane, so these targets can't be scraped.
    kubeControllerManager = { enabled = false }
    kubeScheduler         = { enabled = false }
    kubeEtcd              = { enabled = false }
    kubeProxy             = { enabled = false }

    prometheus = {
      prometheusSpec = {
        # Pick up ServiceMonitors / PrometheusRules from every team namespace.
        serviceMonitorSelectorNilUsesHelmValues = false
        podMonitorSelectorNilUsesHelmValues     = false
        ruleSelectorNilUsesHelmValues           = false
        retention                               = "3d"
        resources = {
          requests = { cpu = "100m", memory = "512Mi" }
        }
      }
    }

    alertmanager = {
      alertmanagerSpec = {
        resources = {
          requests = { cpu = "10m", memory = "32Mi" }
        }
      }
    }

    grafana = {
      adminPassword = random_password.grafana_admin.result
      sidecar = {
        dashboards = {
          enabled         = true
          label           = "grafana_dashboard"
          searchNamespace = "ALL"
        }
      }
    }
  })]
}

# ---------------------------------------------------------------------------
# Teams
# ---------------------------------------------------------------------------

module "team_hello" {
  source = "../../../modules/team-onboarding"

  team                      = "hello"
  environment               = var.environment
  cluster_name              = local.cluster_name
  github_subjects           = ["repo:${var.github_owner}@${var.github_owner_id}/${var.github_repo}@${var.github_repo_id}:ref:refs/heads/main"]
  external_secrets_role_arn = aws_iam_role.external_secrets.arn
  secret_store_chart_path   = "${path.root}/../../../../platform/charts/team-secret-store"

  initial_config = {
    GREETING = "hello from AWS Secrets Manager"
  }

  depends_on = [helm_release.external_secrets]
}
