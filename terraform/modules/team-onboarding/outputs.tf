output "namespace" {
  description = "Namespace the team deploys into."
  value       = kubernetes_namespace_v1.this.metadata[0].name
}

output "ecr_repository_name" {
  description = "ECR repository name (GitHub variable ECR_REPOSITORY)."
  value       = module.ecr.repository_name
}

output "ecr_repository_url" {
  description = "ECR repository URL."
  value       = module.ecr.repository_url
}

output "deploy_role_arn" {
  description = "Role for the app deploy workflow (GitHub variable AWS_DEPLOY_ROLE_ARN)."
  value       = module.deploy_role.role_arn
}

output "secret_store_name" {
  description = "ClusterSecretStore name the team's ExternalSecrets should reference."
  value       = "${var.team}-secrets"
}

output "secret_name" {
  description = "Secrets Manager secret holding the team's config."
  value       = aws_secretsmanager_secret.config.name
}
