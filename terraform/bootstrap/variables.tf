variable "region" {
  description = "AWS region for the state bucket."
  type        = string
  default     = "eu-west-2"
}

variable "project" {
  description = "Short name used as a prefix for every resource."
  type        = string
  default     = "hello-platform"
}

variable "github_owner" {
  description = "GitHub user or organisation that owns the repo."
  type        = string
  default     = "henrikauzins"
}

variable "github_repo" {
  description = "Repository name."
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

variable "budget_alert_email" {
  description = "Where budget alerts go. Put it in terraform.tfvars (git-ignored), not in code."
  type        = string

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.budget_alert_email))
    error_message = "budget_alert_email must be an email address."
  }
}

variable "budget_warn_gbp" {
  description = "First alert: actual monthly spend above this many GBP."
  type        = number
  default     = 20
}

variable "budget_limit_gbp" {
  description = "Second alert (and the budget limit): actual or forecast monthly spend above this many GBP."
  type        = number
  default     = 50
}

variable "gbp_to_usd_rate" {
  description = "GBP to USD rate used to convert the thresholds (AWS Budgets only works in USD). Kept slightly low so alerts fire early."
  type        = number
  default     = 1.25
}
