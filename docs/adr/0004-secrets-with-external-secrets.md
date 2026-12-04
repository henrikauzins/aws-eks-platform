# 0004: Secrets Manager + External Secrets Operator with team-scoped roles

**Status:** accepted

## Context
Apps need config and credentials. Putting them in Git, Helm values or CI variables spreads secrets around. A single operator role that can read every secret would let any namespace read any team's secrets.

## Decision
- Secrets live in AWS Secrets Manager under `<env>/<team>/`.
- External Secrets Operator runs with an EKS Pod Identity role that can **only** `sts:AssumeRole` into `<cluster>-*-secrets` roles.
- `team-onboarding` creates a role per team that can read only `<env>/<team>/*`, and a `ClusterSecretStore` restricted (via `conditions.namespaces`) to that team's namespace.
- The app's `ExternalSecret` turns the JSON keys into environment variables.

## Consequences
- Team A can't read team B's secrets, even by writing its own ExternalSecret.
- Secret changes don't need a redeploy to sync, but pods read env vars at start, so they need a restart to pick up the change.
- The `ClusterSecretStore` is installed through a tiny local Helm chart, so Terraform doesn't need the CRD at plan time.
