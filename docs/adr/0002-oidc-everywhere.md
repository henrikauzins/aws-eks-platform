# 0002: GitHub OIDC for every pipeline, one role per purpose

**Status:** accepted

## Context
Long-lived AWS access keys stored as GitHub secrets can leak, need rotating, and can't be scoped to a branch or an approval step.

## Decision
Every workflow authenticates with GitHub's OIDC token. Each role trusts exactly one `sub` claim:

| Role | Trusted subject | Rights |
|---|---|---|
| `…-gha-terraform-plan` | `repo:…:pull_request` | ReadOnlyAccess + state bucket + seeded secret refresh; EKS admin *view* |
| `…-gha-terraform-apply` | `repo:…:environment:dev` | Admin; EKS cluster-admin |
| `…-<team>-deploy` | `repo:<team repo>:ref:refs/heads/main` | Push to its own ECR repo; `edit` in its own namespace |

The apply role is broad on purpose (it creates IAM, KMS and EKS). The control is the trust policy: only jobs in the `dev` GitHub Environment can assume it, and that environment requires a human approval.

## Consequences
- There are no secrets to rotate. Credentials last an hour (two for long EKS applies).
- A pull request from a branch can plan but can never change anything.
- Next step: pin actions to commit SHAs, since a compromised action could otherwise use the token.
