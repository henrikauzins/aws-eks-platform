output "cluster_name" {
  description = "EKS cluster name (GitHub variable EKS_CLUSTER_NAME)."
  value       = module.eks.cluster_name
}

output "vpc_id" {
  description = "VPC ID."
  value       = module.network.vpc_id
}

output "kubeconfig_command" {
  description = "Run this to use kubectl against the cluster."
  value       = "aws eks update-kubeconfig --name ${module.eks.cluster_name} --region ${var.region}"
}
