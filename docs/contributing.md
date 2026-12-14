# Contributing

Read README.md and the upgrade/security notes before changing inputs or dependency versions. Keep changes focused and review public-interface, resource-replacement, state, and cost effects explicitly.

Run `make fmt-check`, `make init-test`, `make validate`, `make test`, and `make test-scripts`. With pinned local Helm/Kubeconform, run `make test-chart` to render the actual mocked Terraform Grafana plans and check strict Kubernetes schemas. Free Checkov/Gitleaks checks are available through `make security`. CI installs pinned tools and runs the applicable checks without AWS credentials.

Add tests for changed behavior, especially security boundaries and failure propagation. Do not suppress a failing test or claim a deployment passed because a mock did. Never include real credentials, state, plan artifacts, private backend config, or account-specific data in a PR. Review root provider-lockfile updates and upstream module/application changes deliberately.

Source editing or passing CI does not authorize AWS mutations, publishing, merging, or deployment. A real integration/upgrade/teardown test needs a separate reviewed plan and explicit authorization. Do not enable deployment automation as part of validation work.
