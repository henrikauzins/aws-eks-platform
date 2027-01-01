variable "name" {
  description = "Cluster name."
  type        = string
}

variable "kubernetes_version" {
  description = "EKS Kubernetes version. Check what is in standard support with `aws eks describe-cluster-versions`."
       type        = string
}

variable "subnet_ids" {
  description = "Private subnets for the control plane ENIs and the nodes."
  type        = list(string)
}

variable "public_access_cidrs" {
  description = "CIDRs allowed to reach the public API endpoint."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "cluster_admin_arns" {
  description = "IAM principals given cluster-admin (e.g. the Terraform apply role and your own admin role)."
  type        = list(string)
  default     = []
}

variable "cluster_viewer_arns" {
  description = "IAM principals given read-only access (e.g. the Terraform plan role)."
  type        = list(string)
  default     = []
}

variable "log_retention_days" {
  description = "Control plane log retention."
  type        = number
  default     = 7
}

variable "node_instance_types" {
  description = "Instance types for the default node group."
  type        = list(string)
  default     = ["t3.medium"]
}

variable "node_capacity_type" {
  description = "ON_DEMAND or SPOT."
  type        = string
  default     = "ON_DEMAND"

  validation {
    condition     = contains(["ON_DEMAND", "SPOT"], var.node_capacity_type)
    error_message = "Use ON_DEMAND or SPOT."
  }
}

variable "node_desired_size" {
  description = "Starting number of nodes."
  type        = number
  default     = 2
}

variable "node_min_size" {
  description = "Minimum nodes."
  type        = number
  default     = 2
}

variable "node_max_size" {
  description = "Maximum nodes."
  type        = number
  default     = 4
}

variable "node_disk_size_gb" {
  description = "Root volume size per node."
  type        = number
  default     = 30
}
