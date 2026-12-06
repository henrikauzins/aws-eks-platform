# 0006: Cost choices for a personal dev environment

**Status:** accepted

## Context
This runs in a personal AWS account. EKS has a fixed hourly control-plane fee, and NAT gateways and load balancers charge by the hour too.

## Decision
- **One NAT gateway** (`single_nat_gateway = true`). The trade-off: losing that AZ takes away egress for every AZ. Production would use one per AZ.
- **Two t3.medium on-demand nodes** by default, with `SPOT` as a one-line switch.
- **Short retention:** 7 days of control-plane logs, 30 days of flow logs (rejected traffic only), 3 days of Prometheus data with no persistent volume.
- **ECR lifecycle:** keep 20 images, and expire untagged ones after 7 days.
- **AWS Budget** in the bootstrap stack, account-wide, with email alerts when actual spend passes about £20 and £50 a month, plus a forecast alert at £50. It lives in bootstrap so `terraform-destroy` never deletes it. Budgets only work in USD, so the GBP amounts are converted with a slightly low rate and fire a little early.
- **Cost allocation tags** (`Project`, `Environment`, `CostCentre`) on every resource through provider `default_tags`.
- **`terraform-destroy` workflow** to tear everything down between sessions. Only bootstrap (state bucket and roles) stays.
- An optional **Infracost** job comments the monthly cost change on infrastructure PRs.

## Consequences
- About $0.27 an hour while running, close to nothing when destroyed.
- Prometheus data is lost on restart. That's acceptable for a lab, but would need a PVC or Amazon Managed Prometheus in production.
