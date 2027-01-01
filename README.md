# aws-eks-platform: a small internal developer platform on AWS EKS

A self-built platform that gives a service team a **paved road from `git push` to production-style Kubernetes**, with security, observability and cost controls built in rather than bolted on.

Everything is Terraform and GitHub Actions. There are no long-lived AWS keys anywhere, and every infrastructure change goes through a reviewed pull request with a posted `plan`.

## Architecture

```mermaid
flowchart LR
  subgraph GH["GitHub"]
    PR["Pull request"] --> TFPR["terraform-pr<br/>fmt · validate · tflint · checkov<br/>plan posted as PR comment"]
    PR --> APPCI["app-ci<br/>pytest · helm lint · kubeconform · Trivy"]
    MAIN["Merge to main"] --> TFAPPLY["terraform-apply<br/>(approval-gated 'dev' environment)"]
    MAIN --> DEPLOY["app-deploy → reusable<br/>build-and-deploy workflow"]
  end

  TFPR -- "OIDC: plan role (read-only)" --> AWS
  TFAPPLY -- "OIDC: apply role" --> AWS
  DEPLOY -- "OIDC: team deploy role<br/>(own ECR repo + own namespace)" --> AWS

  subgraph AWS["AWS account · eu-west-2"]
    S3[("S3 state<br/>KMS · versioned · native locking")]
    ECR[("ECR<br/>immutable tags · scan on push")]
    SM[("Secrets Manager<br/>dev/TEAM/*")]
    subgraph VPC["VPC · 3 AZs"]
      NLB["NLB (public subnets)"]
      subgraph EKS["EKS · private subnets · KMS-encrypted secrets"]
        direction TB
        HELLO["namespace: hello<br/>Pod Security 'restricted' · quota<br/>default-deny NetworkPolicy · RBAC"]
        MON["monitoring<br/>Prometheus · Alertmanager · Grafana"]
        ESO["external-secrets<br/>(EKS Pod Identity)"]
      end
    end
  end

  NLB --> HELLO
  ESO -- "assumes team-scoped role" --> SM
  ESO -- "syncs Secret" --> HELLO
  MON -- "scrapes /metrics" --> HELLO
  DEPLOY -. "push image" .-> ECR
  HELLO -. "pull image" .-> ECR
```

## What it demonstrates

| Capability | How it's done here |
|---|---|
| **Infrastructure as code** | Terraform with reusable modules (`network`, `eks`, `ecr`, `github-oidc`, `team-onboarding`), remote S3 state with native locking, and two layered stacks per environment ([ADR 0001](docs/adr/0001-two-layer-terraform.md)) |
| **Keyless CI/CD** | GitHub OIDC, with one role per purpose and a narrow trust policy on each: plan (PRs, read-only), apply (approval-gated environment), and a deploy role per team ([ADR 0002](docs/adr/0002-oidc-everywhere.md)) |
| **Reviewed infra changes** | Every PR runs `fmt`, `validate`, `tflint`, `checkov`, and posts a `terraform plan` per stack as a PR comment. Optional Infracost cost diff |
| **Hardened Kubernetes** | API-only access entries, KMS envelope encryption of secrets, private nodes, IMDSv2 with hop limit 1, VPC CNI network policies, STANDARD support policy (no surprise extended-support charges) ([ADR 0003](docs/adr/0003-eks-from-plain-resources.md)) |
| **Multi-tenancy and RBAC** | One `team-onboarding` module call gives a team its namespace (Pod Security `restricted`, quota, limits, default-deny ingress), an ECR repo and a deploy role. RBAC means the deploy role can only touch its own namespace ([ADR 0005](docs/adr/0005-team-isolation.md)) |
| **Secrets management** | AWS Secrets Manager → External Secrets Operator → Kubernetes Secret. The operator has no read access of its own: it assumes a per-team role scoped to `dev/<team>/*` ([ADR 0004](docs/adr/0004-secrets-with-external-secrets.md)) |
| **Supply-chain checks** | Images are scanned with Trivy *before* push (build fails on fixable HIGH/CRITICAL), tags are immutable and set to the git SHA, and ECR scans on push |
| **Safe deploys** | Helm `--atomic --wait`: a release whose pods don't become ready is rolled back automatically. PodDisruptionBudget, zone spread, zero-downtime rolling updates |
| **Observability and SLOs** | kube-prometheus-stack. The app exports RED metrics, ships its own ServiceMonitor and Grafana dashboard, and defines a 99.5% availability SLO with a multi-window burn-rate alert |
| **Paved road** | Services deploy through one reusable workflow (`build-and-deploy.yml`). The `hello` service's own pipeline is a dozen lines of config |
| **FinOps** | Cost allocation tags on everything, an account-wide AWS Budget (alerts at about £20 and £50) that survives teardown, a single NAT gateway, ECR lifecycle rules, short log retention, and a one-click `terraform-destroy` workflow ([ADR 0006](docs/adr/0006-cost-choices.md)) |

## Repository layout

```
terraform/
  bootstrap/            run once locally: state bucket, OIDC provider, plan + apply roles, cost budget
  modules/
    network/            VPC, 3x public + private subnets, NAT, flow logs
    eks/                cluster, access entries, add-ons, managed node group
    ecr/                image repository
    github-oidc/        IAM role trusted by specific GitHub OIDC subjects
    team-onboarding/    the paved road for a new team (AWS + Kubernetes side)
  envs/dev/
    cluster/            layer 1: network, EKS
    platform/           layer 2: External Secrets, monitoring, teams
platform/charts/
  team-secret-store/    ClusterSecretStore usable from one namespace only
charts/hello/           Helm chart for the service (hardened pod, NetworkPolicy, ServiceMonitor, alerts, dashboard)
app/                    Flask service with Prometheus metrics, tests, Dockerfile
.github/workflows/      terraform-pr, terraform-apply, terraform-destroy, app-ci, app-deploy, build-and-deploy (reusable)
docs/adr/               architecture decision records
```

## Getting started

### Prerequisites

- An AWS account, and admin credentials on your laptop for the one-off bootstrap
- Terraform 1.10 or later, the AWS CLI v2, kubectl and Helm

### 1. Bootstrap (once, from your laptop)

```bash
cd terraform/bootstrap
cp terraform.tfvars.example terraform.tfvars   # set budget_alert_email
terraform init
terraform plan     # read every resource it will create before applying
terraform apply
terraform output   # note state_bucket, plan_role_arn, apply_role_arn
```

Bootstrap keeps its own state in a local `terraform.tfstate` (git-ignored), because it creates the bucket every other stack stores its state in. Back that file up somewhere safe. It also creates an account-wide AWS Budget that emails you when actual spend passes about £20 and about £50 in a month (and when the forecast passes £50). AWS sends a confirmation email to the address first; accept it or the alerts won't arrive.

### 2. Configure GitHub

**Settings → Environments → New environment `dev`**: add yourself as a required reviewer and restrict it to the `main` branch.

**Settings → Secrets and variables → Actions → Variables**:

| Variable | Value |
|---|---|
| `TF_STATE_BUCKET` | `state_bucket` output from bootstrap |
| `AWS_PLAN_ROLE_ARN` | `plan_role_arn` output |
| `AWS_APPLY_ROLE_ARN` | `apply_role_arn` output |
| `EKS_CLUSTER_NAME` | `hello-platform-dev` |
| `ECR_REPOSITORY` | `hello` (after step 3) |
| `AWS_DEPLOY_ROLE_ARN` | `hello_deploy_role_arn` output of the platform stack (after step 3) |

**Settings → Branches → Add classic branch protection rule** for `main`:

- Require a pull request before merging (0 approvals, since you can't approve your own PR)
- Do not allow bypassing the above settings, so the rule applies to you as admin too
- Leave force pushes and deletions blocked (the default)

Don't make the `terraform-pr` checks *required* yet. That workflow only runs when a PR touches `terraform/`, `platform/` or its own files, so a required check would leave an app-only PR waiting forever. Revisit this once the pipelines are running.

### 3. Build the platform

Open a PR that touches `terraform/` (the first one can just add your own admin role to `extra_admin_arns`). Review the posted plan, merge, and approve the `dev` deployment. The cluster takes about 15 minutes, the platform stack about 5.

> Before applying, check that `kubernetes_version` is in standard support:
> ``aws eks describe-cluster-versions --query 'clusterVersions[?versionStatus==`STANDARD_SUPPORT`].clusterVersion'``
> Also confirm the pinned Helm chart versions in `envs/dev/platform/variables.tf` (`helm search repo <chart> --versions`).

### 4. Deploy the service

Set `ECR_REPOSITORY` and `AWS_DEPLOY_ROLE_ARN`, then push a change under `app/` (or run **app-deploy** manually). The run summary shows the load balancer URL:

```bash
curl http://<nlb-hostname>/
# {"message": "hello from AWS Secrets Manager", "version": "<git sha>"}
```

### 5. Look around

```bash
aws eks update-kubeconfig --name hello-platform-dev --region eu-west-2
kubectl -n hello get pods,svc,externalsecret,networkpolicy
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
# Grafana on http://localhost:3000, user admin:
terraform -chdir=terraform/envs/dev/platform output -raw grafana_admin_password
```

Alert drill: with traffic running, make half the requests fail, wait for `HelloErrorBudgetFastBurn` to fire (it needs over 7.2% errors on the 5m and 1h windows for 2 minutes), then switch it off.

```bash
kubectl -n hello set env deployment/hello FAULT_RATE=0.5
kubectl -n hello set env deployment/hello FAULT_RATE-
```

Change the greeting without a redeploy: update `dev/hello/config` in Secrets Manager. External Secrets syncs it within the refresh interval, and the next pod restart picks it up.

## Onboarding another team

```hcl
module "team_payments" {
  source = "../../../modules/team-onboarding"

  team                      = "payments"
  environment               = var.environment
  cluster_name              = local.cluster_name
  github_subjects           = ["repo:my-org/payments-service:ref:refs/heads/main"]
  external_secrets_role_arn = aws_iam_role.external_secrets.arn
  secret_store_chart_path   = "${path.root}/../../../../platform/charts/team-secret-store"
}
```

The team's repo then calls the reusable workflow:

```yaml
jobs:
  deliver:
    uses: henrikauzins/aws-eks-platform/.github/workflows/build-and-deploy.yml@main
    with:
      service: payments
      app-path: .
      chart-path: chart
      namespace: payments
      ecr-repository: payments
      cluster-name: hello-platform-dev
      role-arn: ${{ vars.AWS_DEPLOY_ROLE_ARN }}
```

## Cost and teardown

Approximate eu-west-2 on-demand prices while everything is running:

| Item | Approx. per hour |
|---|---|
| EKS control plane | $0.10 |
| 2 × t3.medium nodes | $0.09 |
| NAT gateway (plus data) | $0.05 |
| Network Load Balancer | $0.03 |
| **Total** | **≈ $0.27/hour (≈ $200/month if left on)** |

**Run the `terraform-destroy` workflow when you're done for the day.** It removes the app (so its load balancer is deleted), then the platform stack, then the cluster stack. The state bucket and CI roles from bootstrap stay, so the next `terraform-apply` rebuilds everything. Setting `node_capacity_type = "SPOT"` roughly halves the node cost.

## Roadmap

- [ ] Argo CD (GitOps): CI pushes the image and Argo reconciles the cluster
- [ ] AWS Load Balancer Controller with IP-mode targets, instead of the in-tree NLB integration
- [ ] Karpenter for node autoscaling
- [ ] Backstage software catalog and a scaffolder template that calls `team-onboarding`
- [ ] Multi-account layout with AWS Organizations (separate dev/prod accounts, SCPs)
- [ ] Pin GitHub Actions to commit SHAs (Dependabot already keeps actions, pip, Docker and Terraform providers up to date)
