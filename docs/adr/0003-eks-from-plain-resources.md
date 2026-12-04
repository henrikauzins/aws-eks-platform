# 0003: Build EKS from plain AWS resources instead of a community module

**Status:** accepted

## Context
`terraform-aws-modules/eks` is excellent but large. Its many inputs and frequent major versions hide what's actually being created, and this repo exists partly to show that understanding.

## Decision
The `eks` module uses `aws_eks_cluster`, `aws_eks_node_group`, `aws_eks_addon` and `aws_eks_access_entry` directly. Notable settings:
- `authentication_mode = "API"` and `bootstrap_cluster_creator_admin_permissions = false`: every admin is an explicit, reviewable access entry, and there's no `aws-auth` ConfigMap.
- Secrets envelope encryption with a customer-managed KMS key.
- `upgrade_policy.support_type = "STANDARD"`: a version past standard support is upgraded rather than silently billed for extended support.
- Launch template with IMDSv2 required and hop limit 1, so pods can't borrow the node's IAM role.
- VPC CNI installed with `enableNetworkPolicy`, so NetworkPolicies are enforced without Calico.
- The Pod Identity agent, so workloads get IAM roles without per-cluster OIDC providers.

## Consequences
- About 300 lines to own and keep current, instead of a version pin.
- Features like Karpenter or Fargate profiles have to be added by hand.
