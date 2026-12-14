# Review a failed teardown

Use `make destroy-plan` to inspect planned destruction and `make destroy` for Terraform-managed teardown.

If Terraform stops, identify the failed resource and the dependent resources. Confirm the backend bucket and key, Terraform workspace, AWS account and region, and expected EKS cluster and VPC. Verify ownership before touching any dependency. Keep a protected, recoverable state backup before planning a state repair. Review a fresh plan after correcting the underlying problem.

Where a dependency requires manual action, use its documented recovery procedure and review the exact target before execution. Avoid deleting an entire namespace or broadly purging a VPC to resolve one blocked resource. [Terraform state guidance](https://developer.hashicorp.com/terraform/cli/state)
