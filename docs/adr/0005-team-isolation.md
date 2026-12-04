# 0005: Team isolation with access entries, RBAC groups and namespace guard-rails

**Status:** accepted

## Context
Several teams share one cluster. Each must be able to deploy on its own without being able to affect anyone else.

## Decision
`team-onboarding` gives each team:
- An **EKS access entry** for its deploy role, mapped to the Kubernetes group `<team>-deployers` (not an EKS access policy). Normal RBAC therefore applies and can be extended.
- A **RoleBinding** to the built-in `edit` ClusterRole in its namespace only, plus a small Role for platform CRDs (`ServiceMonitor`, `PrometheusRule`, `ExternalSecret`).
- **Pod Security Admission `restricted`** (enforce/audit/warn): no root, no privilege escalation, capabilities dropped, seccomp on.
- A **ResourceQuota** and **LimitRange**, so one team can't starve the nodes, plus a cap of one LoadBalancer Service.
- A **default-deny ingress NetworkPolicy**. Each service opens exactly what it needs in its own chart.

## Consequences
- Onboarding is one module block, and every team gets the same guard-rails.
- Egress isn't restricted yet. A default-deny egress policy with DNS and AWS endpoint allowances is the next step.
