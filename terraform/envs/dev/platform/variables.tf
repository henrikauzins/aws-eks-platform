variable "region" {
  description = "AWS region."
  type        = string
  default     = "eu-west-2"
}

variable "project" {
  description = "Project prefix (must match ../cluster)."
  type        = string
  default     = "hello-platform"
}

variable "environment" {
  description = "Environment name (must match ../cluster)."
  type        = string
  default     = "dev"
}

variable "github_owner" {
  description = "GitHub owner."
  type        = string
  default     = "henrikauzins"
}

variable "github_repo" {
  description = "GitHub repo."
  type        = string
  default     = "aws-eks-platform"
}

# GitHub puts these immutable IDs in the OIDC `sub` claim for repos created,
# renamed or transferred after 15 July 2026, e.g.
#   repo:henrikauzins@37082293/aws-eks-platform@1483219489:pull_request
# Matching on IDs also means a re-registered owner or repo name can't
# reuse our trust policies. Find them with:
#   gh api repos/<owner>/<repo> --jq '.owner.id, .id'
variable "github_owner_id" {
  description = "Numeric ID of the GitHub owner (immutable)."
  type        = number
  default     = 37082293
}

variable "github_repo_id" {
  description = "Numeric ID of the GitHub repository (immutable)."
  type        = number
  default     = 1483219489
}

# Pinned chart versions. Bump deliberately, through a PR, after reading the
# release notes:  helm search repo <repo>/<chart> --versions | head
variable "external_secrets_chart_version" {
  description = "external-secrets Helm chart version."
  type        = string
  default     = "2.15.0"
}

variable "kube_prometheus_stack_chart_version" {
  description = "kube-prometheus-stack Helm chart version."
  type        = string
  default     = "94.5.0"
}
