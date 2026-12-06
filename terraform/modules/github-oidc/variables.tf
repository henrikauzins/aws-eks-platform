variable "role_name" {
  description = "Name of the IAM role GitHub Actions will assume."
  type        = string
}

variable "description" {
  description = "What the role is for."
  type        = string
  default     = "Assumed by GitHub Actions through OIDC"
}

variable "subjects" {
  description = "Allowed OIDC 'sub' claims, e.g. repo:owner/repo:ref:refs/heads/main."
  type        = list(string)

  validation {
    condition     = length(var.subjects) > 0 && alltrue([for s in var.subjects : startswith(s, "repo:")])
    error_message = "Give at least one subject, each starting with 'repo:'. Never use a wildcard for the whole repo owner."
  }
}

variable "managed_policy_arns" {
  description = "AWS managed or customer managed policies to attach."
  type        = list(string)
  default     = []
}

variable "create_inline_policy" {
  description = "Attach inline_policy_json to the role. A plain bool so the resource count is known at plan time, even when the JSON itself is only known after apply."
  type        = bool
  default     = false
}

variable "inline_policy_json" {
  description = "Inline policy document (JSON). Used only when create_inline_policy is true."
  type        = string
  default     = null
}

variable "max_session_duration" {
  description = "Maximum session length in seconds."
  type        = number
  default     = 3600
}
