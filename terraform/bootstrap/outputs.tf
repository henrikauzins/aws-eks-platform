output "state_bucket" {
  description = "Put this in the backend block of each environment root."
  value       = aws_s3_bucket.state.bucket
}

output "plan_role_arn" {
  description = "GitHub repository variable AWS_PLAN_ROLE_ARN."
  value       = module.plan_role.role_arn
}

output "apply_role_arn" {
  description = "GitHub repository variable AWS_APPLY_ROLE_ARN."
  value       = module.apply_role.role_arn
}

output "budget_thresholds_usd" {
  description = "The USD amounts the GBP budget alerts were converted to."
  value = {
    warn  = local.budget_warn_usd
    limit = local.budget_limit_usd
  }
}
