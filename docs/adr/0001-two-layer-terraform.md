# 0001: Split each environment into a cluster layer and a platform layer

**Status:** accepted

## Context
The Kubernetes and Helm providers need the cluster's endpoint and CA to configure themselves. If those come from a cluster created in the same plan, the first `plan` has unknown provider configuration. The result is fragile behaviour, and sometimes a plan that can't be produced at all. It also puts AWS networking and in-cluster add-ons in one blast radius and one state file.

## Decision
Each environment has two roots:
- `envs/dev/cluster`: VPC, EKS, access entries, budget (AWS provider only)
- `envs/dev/platform`: External Secrets, monitoring, team onboarding (AWS, Kubernetes, Helm). It finds the cluster by name with a data source.

The apply pipeline runs them in order. The PR pipeline skips the platform plan until the cluster exists.

## Consequences
- Plans are reliable from an empty account, and each state file is smaller and quicker to refresh.
- A bad Helm change can't touch the VPC or the cluster.
- Two applies instead of one, plus a naming contract between the layers (`<project>-<env>`).
