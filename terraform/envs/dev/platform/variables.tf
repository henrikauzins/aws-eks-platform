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

# Pinned chart versions. Bump deliberately, through a PR, after reading the
# release notes:  helm search repo <repo>/<chart> --versions | head
variable "external_secrets_chart_version" {
  description = "external-secrets Helm chart version."
  type        = string
  default     = "0.10.4"
}

variable "kube_prometheus_stack_chart_version" {
  description = "kube-prometheus-stack Helm chart version."
  type        = string
  default     = "65.1.1"
}
