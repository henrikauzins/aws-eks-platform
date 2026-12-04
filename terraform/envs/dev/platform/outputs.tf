output "hello_namespace" {
  description = "Namespace for the hello service."
  value       = module.team_hello.namespace
}

output "hello_ecr_repository" {
  description = "GitHub variable ECR_REPOSITORY."
  value       = module.team_hello.ecr_repository_name
}

output "hello_deploy_role_arn" {
  description = "GitHub variable AWS_DEPLOY_ROLE_ARN."
  value       = module.team_hello.deploy_role_arn
}

output "hello_secret_store" {
  description = "ClusterSecretStore for the hello namespace."
  value       = module.team_hello.secret_store_name
}

output "grafana_admin_password" {
  description = "Grafana admin password (user: admin). terraform output -raw grafana_admin_password"
  value       = random_password.grafana_admin.result
  sensitive   = true
}

output "grafana_port_forward" {
  description = "Open Grafana on http://localhost:3000."
  value       = "kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80"
}
