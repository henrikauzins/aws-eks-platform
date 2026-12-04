output "role_arn" {
  description = "ARN of the role, to put in the GitHub workflow."
  value       = aws_iam_role.this.arn
}

output "role_name" {
  description = "Name of the role."
  value       = aws_iam_role.this.name
}
