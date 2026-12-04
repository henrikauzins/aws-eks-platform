variable "region" {
  description = "AWS region."
  type        = string
  default     = "eu-west-2"
}

variable "project" {
  description = "Project prefix. Must match the bootstrap root so the CI role names line up."
  type        = string
  default     = "hello-platform"
}

variable "environment" {
  description = "Environment name."
  type        = string
  default     = "dev"
}

variable "github_owner" {
  description = "GitHub owner, for tagging."
  type        = string
  default     = "henrikauzins"
}

variable "github_repo" {
  description = "GitHub repo, for tagging."
  type        = string
  default     = "aws-eks-platform"
}

variable "vpc_cidr" {
  description = "VPC CIDR (/16)."
  type        = string
  default     = "10.20.0.0/16"
}

variable "kubernetes_version" {
  description = "EKS version. Pick one in standard support: aws eks describe-cluster-versions --query 'clusterVersions[?versionStatus==`STANDARD_SUPPORT`].clusterVersion'"
  type        = string
  default     = "1.34"
}

variable "node_instance_types" {
  description = "Node instance types."
  type        = list(string)
  default     = ["t3.medium"]
}

variable "node_capacity_type" {
  description = "ON_DEMAND or SPOT. SPOT roughly halves node cost; fine for a lab."
  type        = string
  default     = "ON_DEMAND"
}

variable "extra_admin_arns" {
  description = "Your own IAM role/user ARN(s) so you can run kubectl locally."
  type        = list(string)
  default     = []
}

variable "monthly_budget_usd" {
  description = "Monthly cost budget for alerts."
  type        = number
  default     = 60
}

variable "budget_alert_email" {
  description = "Where budget alerts go. Set in GitHub as TF_VAR_budget_alert_email."
  type        = string
}
