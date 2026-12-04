output "repository_name" {
  description = "Repository name."
  value       = aws_ecr_repository.this.name
}

output "repository_arn" {
  description = "Repository ARN."
  value       = aws_ecr_repository.this.arn
}

output "repository_url" {
  description = "Full repository URL for docker push."
  value       = aws_ecr_repository.this.repository_url
}

output "kms_key_arn" {
  description = "KMS key used for image encryption (pushers need it)."
  value       = aws_kms_key.this.arn
}
