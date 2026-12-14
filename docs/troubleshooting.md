# Troubleshooting

## Configuration or validation failures

Copy and edit the example inputs. `public_access_cidrs` is required; the documentation-only address must be replaced. World-open and empty CIDRs are rejected. Both Grafana secret ARNs must be set together, or both empty to disable Grafana. Public ingress additionally requires HTTPS and a valid ACM ARN in the configured region.

Run `make init-test` and `make validate` for backend-disabled static checks. Run `make init` again before using a real remote backend. Do not disable validation to bypass an invalid configuration. If your profile cannot reach the actual EKS API, Terraform's Helm/Kubernetes operations cannot complete; fix deliberate network access rather than opening the API to the world.

## Grafana access

By default there is no public ingress. Check the intended Kubernetes context, then use `kubectl -n monitoring port-forward svc/grafana 3000:80` and open localhost. If Grafana is absent, confirm both secret ARN inputs were deliberately configured. Do not print the secret values or publish logs containing credentials.

For explicit public HTTPS, verify certificate status/domain coverage and DNS separately; local ARN validation does not query ACM. Refer to the vendor chart upgrade notes when probe, schema, or application behavior changes. Persistence remains disabled, so local Grafana data may disappear on pod replacement.

## Failed tests or scans

The test command must report real suites and propagate errors. A missing expected test suite is a failure. Provider installation/socket errors are environment failures, not successful tests. Review new scanner findings; do not blanket-ignore them. The one historical Gitleaks exception is an EFS identifier, not a general credential waiver.

## Destroy dependency failures

Do not retry through automatic state removal or broad force deletion. Inspect the Terraform error and ownership/dependencies, retain a secure state backup, and read recovery.md. Verify the intended backend, AWS account, and ownership before any manual repair.
