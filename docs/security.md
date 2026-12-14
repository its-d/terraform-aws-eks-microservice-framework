# Security boundaries and verification

This is a reference implementation. Its local checks do not establish production readiness or the security of an existing deployed account.

## Inputs and exposure

EKS public API CIDRs must be explicitly provided and cannot be empty or world-open. IAM authentication and authorization remain required. Grafana has no public ingress by default; explicit ingress requires HTTPS, a region-matching ACM ARN, and trusted IPv4 CIDRs. The ALB listener uses that allowlist, and Grafana sets the Secure cookie flag. ARN validation does not contact ACM or verify certificate status/domain coverage.

IRSA trust policies restrict audience and service-account subject. Some role/policy names remain fixed, so multiple stacks need a deliberate account/naming design. Broader workload permissions and third-party module internals require deployment-specific review.

## Secrets and artifacts

Do not commit real `.tfvars`, backend configuration, AWS credentials, kubeconfigs, state, saved plans, or secret files. Examples contain placeholders only. The root provider lockfile and Terraform test files are intentionally tracked.

Terraform reads Grafana credentials and creates a Kubernetes Secret. Grafana reads the Secret as files. Helm receives only file paths and the Secret name. Terraform state and saved plans still contain the credential values. Use a properly protected backend with encryption, restricted access, locking, recovery, and auditability. Keep plan access/retention limited. Workload-side secret retrieval would require a separately designed change if state omission is a requirement.

Create credentials through an approved secret-management process and supply existing secret ARNs. Avoid placing plaintext secrets in command-line arguments or files tracked by Git.

## Checks and limitations

Native Terraform tests use mocked providers. Python command tests use fake CLI programs. Neither reaches AWS. Checkov and Gitleaks are free local CLIs; cloud uploads are disabled in the documented Checkov command. They do not prove all dependencies are safe or all possible credentials are absent.

CI checks configuration and history without AWS credentials. It does not apply Terraform or upload saved production plans. Dependency upgrades must be reviewed, pinned, and verified against vendor advisories.

## Destructive operations

Routine teardown uses Terraform's confirmation. Recovery requires operator review of state, resource ownership, and the exact proposed change. See [recovery guidance](recovery.md).

The history scan ignores exactly one reviewed historical Gitleaks fingerprint: a non-secret EFS access-point identifier in a README. The ignore does not cover a file pattern or future commits. Re-evaluate any new alert rather than broadening the exception.

## Control coverage and operational evidence

| Control | What the repository verifies | Evidence from a deployed environment |
| --- | --- | --- |
| Network exposure | Terraform rejects empty and world-open cluster API CIDRs. Rendered Grafana configuration defaults to no ingress and uses an HTTPS listener when opted in. | Verify effective routes, security groups, certificate coverage, and who can reach the API and Grafana. |
| Workload identity | Mocked tests verify the IRSA audience and exact service account subjects. The load balancer controller policy is paired with the pinned upstream controller release. | Review effective IAM permissions, account boundaries, and access logs. Restrict Grafana log and metrics access to the deployment's needs. |
| Audit | The EKS configuration enables API, audit, and authenticator control plane logs. | Verify log delivery, retention, encryption, access reviews, and alert handling. |
| State and secrets | Git checks look for credentials and ignore local state and configuration. The backend example requests encryption. | Verify the actual state bucket's access, encryption, versioning, locking, and recovery. Terraform state and historical Helm revisions can contain Grafana credentials. |
| Dependency integrity | CI action references, Terraform module and provider selections, and application chart versions and image digests are pinned. | Review image digests and current vendor advisories before rollouts and maintain a patch process. |

These controls are a starting point for deployment-specific reviews. A framework-specific compliance assessment requires a named standard, a defined environment, and operating evidence. [AWS EKS security best practices](https://docs.aws.amazon.com/eks/latest/best-practices/security.html)

## Remaining rendered checks and image findings

- NetworkPolicy checks remain open for both workloads. Amazon VPC CNI does not enforce Kubernetes NetworkPolicy on Fargate. If the deployment requires per-workload isolation, design and verify security groups for Fargate Pods around the actual ALB, DNS, Kubernetes API, and AWS service traffic. [AWS NetworkPolicy limits](https://docs.aws.amazon.com/eks/latest/userguide/cni-network-policy.html) and [security groups for Pods](https://docs.aws.amazon.com/eks/latest/userguide/security-groups-for-pods.html)
- The load balancer controller needs its Kubernetes API token to reconcile resources. The controller retains its dedicated service account. Grafana disables its default Kubernetes API token and uses its own separately projected IRSA token for CloudWatch. Verify IRSA and controller RBAC in the deployed cluster. [AWS IAM guidance](https://docs.aws.amazon.com/eks/latest/best-practices/identity-and-access-management.html)
- Grafana retains its chart UID 472 and non-root execution. The scanner prefers higher UIDs, but changing the UID requires verifying image and volume ownership first.
- Both workloads set matching CPU and memory requests and limits. These are starting points. Fargate rounds reservations and includes platform overhead. Review capacity and costs before rollout. [AWS Fargate Pod sizing](https://docs.aws.amazon.com/eks/latest/userguide/fargate-pod-configuration.html)
- Grafana disables the bundled Tempo data source. The Tempo dependency matches still exist on disk in the pinned image. The pinned controller also includes a flagged YAML library. The reviewed newer controller 3.7.1 source still uses yamlutils 0.26.0. Upgrade and rescan when a compatible fixed upstream build is available. [Grafana plugin settings](https://grafana.com/docs/grafana/latest/setup-grafana/configure-grafana/#disable_plugins) and [yamlutils advisory](https://github.com/go-openapi/swag/security/advisories/GHSA-hwp8-w8pv-xq8f)

### Fargate workload isolation

Use separate, existing security groups and the example selectors in [pod security group policies](examples/fargate-security-group-policies.yaml.example) if the deployment requires pod-level network isolation. The example uses placeholders and is outside the default Terraform deployment. Replace both IDs with groups in the cluster VPC. Verify policies against newly scheduled pods and check the attached ENI groups.

Review traffic in both directions before rollout. Include the control plane, CoreDNS, and the kubelet and probes. Allow the controller webhook from its intended control-plane source and controller access to the required AWS endpoints. For Grafana, include CloudWatch and STS and, when ingress is enabled, the ALB backend and health checks. Verify actual allowed and denied paths in the target account. [AWS guidance on applying security groups to Fargate Pods](https://docs.aws.amazon.com/eks/latest/userguide/sg-pods-example-deployment.html)
