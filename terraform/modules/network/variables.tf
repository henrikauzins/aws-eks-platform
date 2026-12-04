variable "name" {
  description = "Name prefix for the VPC and its resources."
  type        = string
}

variable "cidr_block" {
  description = "VPC CIDR. Must be a /16 so the /20 subnet maths works."
  type        = string
  default     = "10.20.0.0/16"

  validation {
    condition     = endswith(var.cidr_block, "/16")
    error_message = "Use a /16 CIDR block."
  }
}

variable "az_count" {
  description = "How many availability zones to spread across."
  type        = number
  default     = 3

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 4
    error_message = "EKS needs at least 2 AZs; this module supports up to 4."
  }
}

variable "single_nat_gateway" {
  description = "One shared NAT gateway (cheap) instead of one per AZ (resilient)."
  type        = bool
  default     = true
}

variable "flow_log_retention_days" {
  description = "How long to keep VPC flow logs."
  type        = number
  default     = 30
}
