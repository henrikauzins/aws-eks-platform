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
