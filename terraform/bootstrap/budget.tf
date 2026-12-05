# ---------------------------------------------------------------------------
# Account-wide cost guard-rail
# ---------------------------------------------------------------------------
# Lives in bootstrap (not envs/dev/cluster) on purpose: the terraform-destroy
# workflow tears the cluster stack down every evening, and a budget defined
# there would be deleted with it. Bootstrap is never destroyed, so these alerts
# keep watching the whole account even when nothing else is running.
#
# AWS Budgets always works in USD, even on an account invoiced in GBP, so the
# GBP amounts are converted with a deliberately low exchange rate. That makes
# each alert fire slightly *before* the real GBP figure, never after.

locals {
  budget_warn_usd  = ceil(var.budget_warn_gbp * var.gbp_to_usd_rate)
  budget_limit_usd = ceil(var.budget_limit_gbp * var.gbp_to_usd_rate)
}

resource "aws_budgets_budget" "monthly" {
  name         = "${var.project}-account-monthly"
  budget_type  = "COST"
  limit_amount = tostring(local.budget_limit_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  # Early warning: actual spend this month has passed about £20.
  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = local.budget_warn_usd
    threshold_type             = "ABSOLUTE_VALUE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_alert_email]
  }

  # Hard line: actual spend this month has passed about £50.
  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = local.budget_limit_usd
    threshold_type             = "ABSOLUTE_VALUE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_alert_email]
  }

  # Heads-up: at the current rate the month will end above about £50
  # (typically a cluster that was left running).
  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = local.budget_limit_usd
    threshold_type             = "ABSOLUTE_VALUE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.budget_alert_email]
  }
}
