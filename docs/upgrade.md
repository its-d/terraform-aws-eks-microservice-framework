# Upgrade and compatibility notes

This hardening branch changes behavior. Review the saved plan before applying it; local mocked tests do not establish a safe live migration.

## Inputs and network exposure

`public_access_cidrs` is required and rejects empty/world-open lists. Replace the documentation address in the example with the actual trusted CIDRs. Public Grafana ingress now defaults off. To retain intended public ingress, explicitly enable it, enable HTTPS, and supply the region-matching ACM ARN, both secret ARNs, and trusted IPv4 source networks in `grafana_ingress_cidrs`. The ALB will restrict inbound access to those networks. Leaving the new ingress flag at its default can remove an existing ALB/ingress during apply.

`make plan` no longer creates or rotates credentials. Configure existing secret ARNs. A partial ARN pair is rejected.

## Kubernetes

The configurable `kubernetes_version` defaults to 1.35 instead of the former hardcoded 1.33. First determine the actual deployed version. Preserve it explicitly until you have reviewed a sequential upgrade plan; EKS upgrades must proceed one minor version at a time. Check current AWS support, add-on compatibility, backups, disruption, and charges. No cluster was inspected or upgraded as part of this code change.

## Grafana

Chart 8.5.12/Grafana 11.3.0 is replaced by chart 15.0.0/Grafana 13.4.0 from `https://grafana-community.github.io/helm-charts`. Read the vendor migration guidance for every intervening major application/chart release. Chart schema/type validation and image defaults changed. Terraform provisions a new Grafana admin Secret that is mounted as files. The Secrets Manager inputs stay the same. Review historical Helm revisions and state as sensitive material. Automatic dashboard downloads and the optional Helm test hook were removed. If you relied on the bundled dashboard, save or export it and use your normal reviewed provisioning process. This repository's configuration is rendered locally, but that does not prove plugin, database, alert, or dashboard migration behavior.

Back up any real Grafana data and configuration through the appropriate supported mechanism before upgrading. Persistence was disabled in the old code and remains disabled; do not assume a database will survive replacement. Verify the actual image tag/digest, authentication, plugins, dashboards, and probes in a separately approved environment. Helm atomic rollback does not guarantee reversal of application database migrations.

## Dependencies, backend, and teardown

The EKS module remains upstream v20.37.2 and VPC remains v5.21.0, now pinned by immutable commit. Provider selections are recorded in the root `.terraform.lock.hcl`. Changing registry source syntax to a Git source changes downloads, not the intended module resource addresses. Review a real plan for unexpected changes instead of assuming no replacement.

Review and secure your existing backend separately. This branch does not provision or certify S3 backend access, versioning, locking, or recovery. Keep saved plans private and do not commit account configuration or credentials.

Routine destroy now uses Terraform directly. It does not invoke force cleanup or delete state entries. The broad cleanup wrappers and implicit kubeconfig changes were removed. See [recovery guidance](recovery.md).

## Load Balancer Controller

The chart and upstream IAM policy are paired at AWS Load Balancer Controller 3.6.3. For existing installs, check the [controller upgrade notes](https://github.com/kubernetes-sigs/aws-load-balancer-controller/releases/tag/v3.6.3) and reconcile the required CRDs before upgrading. Helm upgrades do not automatically update existing CRDs. Review the new policy with the deployment owner.
