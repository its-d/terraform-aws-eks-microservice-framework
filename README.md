# Terraform EKS Fargate reference implementation

A modular Terraform reference implementation for EKS on Fargate with VPC networking, IAM/IRSA, the AWS Load Balancer Controller, and optional Grafana. It is not a production-readiness certification. No automated deployment or durable Grafana storage is included.

## Requirements

- Terraform >= 1.7 (CI is pinned to the version in `.github/workflows/ci.yml`).
- AWS CLI v2 and an explicitly selected AWS account/profile and region for real operations.
- Network access to the selected EKS API for Terraform's Kubernetes/Helm operations.
- `kubectl` for local Grafana access; Helm CLI for optional chart rendering.
- Python 3 for command-safety tests. Checkov/Gitleaks are optional free local security tools.

## Review compatibility before upgrading

See [the upgrade notes](docs/upgrade.md) before applying this branch to existing infrastructure. Required API CIDRs, public ingress opt-in, EKS version changes, Grafana's major-version upgrade, and teardown changes can affect existing deployments. No live upgrade or new deployment has been verified by the local test suite.

## Configure and review

```bash
cp terraform.tfvars.example terraform.tfvars
cp backend.hcl.example backend.hcl
# Edit region, identifier, public_access_cidrs, and your existing backend settings.
# The example 203.0.113.10/32 is documentation-only; replace it with your actual CIDR.
make init
make plan
# Review plan.tfplan, costs, account, region, and intended changes before any apply.
```

`make plan` does not create or rotate Secrets Manager secrets. It still reads AWS and may create a local saved plan containing sensitive data. State/plan files and backend configuration must remain private.

Grafana is disabled while both secret ARN inputs are empty. Set both ARNs to enable it. Create the secrets separately through your approved secret-management process and supply only their ARNs.

The EKS API requires explicit valid CIDRs. Empty lists and world-open IPv4/IPv6 CIDRs are rejected. `make confirm-ip` prints your observed public IP and an example configuration line; it does not edit files. An API CIDR is a network boundary, not a substitute for IAM authentication.

## Grafana access

Grafana defaults to a ClusterIP service without public ingress. With a deployment you are authorized to access:

```bash
kubectl -n monitoring port-forward svc/grafana 3000:80
# Open http://127.0.0.1:3000 using the configured admin credentials.
```

Public ALB ingress is opt-in. Set `grafana_ingress_enabled = true`, `enable_https = true`, both Grafana secret ARNs, a valid ACM certificate ARN in the deployment region, and trusted IPv4 source networks in `grafana_ingress_cidrs`. Provide an appropriate domain/DNS arrangement. Local validation checks ARN shape and region; it does not prove certificate issuance, ownership, coverage, or live TLS behavior.

Grafana chart 15.0.0 (Grafana 13.4.0 default image) is pinned from the maintained community repository. Persistence remains disabled: user-created dashboards and other local data can be lost when a pod is replaced. The chart configures a CloudWatch data source. Install reviewed dashboards separately. The default deployment does not fetch dashboards at startup. EFS persistence is tracked in issue #15; this project does not configure SNS alerts.

## Credential-free checks

```bash
make fmt-check
make init-test
make validate
make test
make test-scripts
# If Helm and Kubeconform are installed (downloads public charts/schemas, no cluster):
make test-chart
# If the free CLIs are installed:
make security
```

Tests use mocked providers and no AWS credentials. The test runner rejects missing required suites and propagates initialization/test failures. CI runs formatting, validation, mocked tests, command-safety tests, and local security scanning. After backend-disabled checks, run `make init` again before real state operations.

Tests cover security input rejection, Grafana exposure/TLS settings, IRSA audience/service-account trust, failure propagation, plan behavior, and refusal of automatic force cleanup. They do not prove real EKS scheduling, certificate provisioning, AWS notification delivery, or a successful live upgrade.

## Operate deliberately

| Command | Behavior |
| --- | --- |
| `make apply` | Applies the previously saved `plan.tfplan`; review it first. |
| `make destroy-plan` | Saves a destruction plan for review. |
| `make destroy` | Runs ordinary Terraform destroy with its confirmation prompt. |
| `make destroy-retry` | Refuses automatic force cleanup and points to recovery documentation. |
| `make outputs` | Prints outputs, which can include sensitive data if outputs change. |

Normal destroy no longer invokes state removal, forced namespace deletion, or VPC/ENI purging. For a failed teardown, read [recovery guidance](docs/recovery.md);

## Security, reproducibility, and limitations

- Terraform copies values from Secrets Manager to a Kubernetes Secret. Grafana reads them from files and Helm receives references. Terraform state and plans still contain sensitive values. Protect backend access, encryption, locking, and plan artifacts; see [security notes](docs/security.md).
- EKS and VPC module sources are pinned to upstream commits. Commit the root provider lockfile; review dependency updates and re-run checks deliberately.
- EKS defaults to 1.35. Verify the AWS support calendar before deployment, and upgrade existing clusters one minor at a time. Do not skip directly from an old deployed version to the new default.
- Some IAM names are fixed. Setting `ENV` alone does not isolate deployments. Use separate backends/accounts and review name collisions before attempting multiple stacks.
- The default network creates a NAT gateway and other chargeable AWS resources. This code is not a no-cost deployment; local mocked checks do not provision those resources.
- No automatic CD, durable Grafana storage, production SLO, or exhaustive vulnerability assessment is provided. See open issues #6, #7, and #15 for work/evidence still to review; tests added on an unmerged branch do not close #6 by themselves.

## Documentation and license

[Architecture](docs/architecture.md), [security](docs/security.md), [upgrade notes](docs/upgrade.md), [recovery](docs/recovery.md), [contributing](docs/contributing.md), and [troubleshooting](docs/troubleshooting.md).

Apache License 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
