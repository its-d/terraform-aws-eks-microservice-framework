# Grafana module

Deploys the monitoring namespace and Grafana chart 15.0.0 (default Grafana 13.4.0), with CloudWatch data source configuration and a dedicated IRSA service account.

```hcl
module "grafana" {
  source                = "./modules/grafana"
  region                = var.region
  grafana_user_arn      = var.grafana_admin_user_arn
  grafana_pwd_arn       = var.grafana_admin_pwd_arn
  grafana_irsa_role_arn = module.iam_irsa.grafana_irsa_role_arn
  # ingress_enabled defaults false; no public ALB ingress is created.
}
```

Use `kubectl -n monitoring port-forward svc/grafana 3000:80` for local access after an approved deployment. Public ingress requires `ingress_enabled = true`, `enable_https = true`, a valid `certificate_arn` in the same region, and a nonempty `ingress_cidrs` IPv4 allowlist. Certificate status and DNS are operational responsibilities.

Terraform copies Secrets Manager values to a Kubernetes Secret that Grafana mounts as files. Helm receives references to that Secret. Terraform state and plans still contain sensitive values. Protect state/plans. Persistence is disabled: user-created data can be lost on pod replacement. Read root docs/upgrade.md before migrating an existing Grafana deployment. Neither native mocks nor chart rendering proves live migration or data delivery.
