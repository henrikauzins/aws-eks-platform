variable "team" {
  description = "Team or service name. Used for the namespace, ECR repo and role names."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,30}$", var.team))
    error_message = "Lowercase letters, numbers and hyphens only (DNS-safe)."
  }
}

variable "environment" {
  description = "Environment name, used in the Secrets Manager path."
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster to onboard onto."
  type        = string
}

variable "github_subjects" {
  description = "OIDC subjects allowed to deploy, e.g. [\"repo:org/service:ref:refs/heads/main\"]."
  type        = list(string)
}

variable "external_secrets_role_arn" {
  description = "IAM role the External Secrets Operator runs as."
  type        = string
}

variable "secret_store_chart_path" {
  description = "Path to the local Helm chart that renders a team ClusterSecretStore."
  type        = string
}

variable "initial_config" {
  description = "Seed values for the team's Secrets Manager secret (non-sensitive defaults only)."
  type        = map(string)
  default     = {}
}

variable "quota" {
  description = "Namespace resource quota."
  type = object({
    requests_cpu    = string
    requests_memory = string
    limits_cpu      = string
    limits_memory   = string
    pods            = string
    load_balancers  = string
  })
  default = {
    requests_cpu    = "1"
    requests_memory = "1Gi"
    limits_cpu      = "2"
    limits_memory   = "2Gi"
    pods            = "20"
    load_balancers  = "1"
  }
}
