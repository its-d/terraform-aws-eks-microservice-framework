# Copyright 2025 Darian Lee
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

/*
------------------------
* Resource: Grafana Admin and Password Secrets
* Description: Secret for Grafana admin user/password
* Variables:
  - grafana_user_arn
  - grafana_pwd_arn
------------------------
*/
data "aws_secretsmanager_secret_version" "sm_user_version" {
  secret_id = var.grafana_user_arn
}

data "aws_secretsmanager_secret_version" "sm_pwd_version" {
  secret_id = var.grafana_pwd_arn
}

/*
-------------------------
* Resource: Kubernetes Namespace
* Description: Creates a Kubernetes namespace for monitoring resources.
* Variables: None
-------------------------
*/
resource "kubernetes_namespace" "monitoring" {
  metadata { name = "monitoring" }
}

# Keep Grafana credentials out of Helm release values. Terraform state still
# contains the Secret and Secrets Manager data source values.
resource "kubernetes_secret_v1" "grafana_admin" {
  metadata {
    name      = "grafana-admin-files"
    namespace = kubernetes_namespace.monitoring.metadata[0].name
  }

  type = "Opaque"
  data = {
    "admin-user"     = data.aws_secretsmanager_secret_version.sm_user_version.secret_string
    "admin-password" = data.aws_secretsmanager_secret_version.sm_pwd_version.secret_string
  }
}

/*
-------------------------
* Resource: Helm Release for Grafana
* Description: Deploys Grafana using the official Helm chart with ALB ingress.
* Variables:
  - grafana_admin_user
  - grafana_admin_password
  - region
-------------------------
*/
locals {
  grafana_values = templatefile("${path.module}/values/grafana-values.yaml", {
    region           = var.region
    grafana_irsa_arn = var.grafana_irsa_role_arn
    admin_secret     = kubernetes_secret_v1.grafana_admin.metadata[0].name
  })
}

resource "helm_release" "grafana" {
  name            = "grafana"
  namespace       = kubernetes_namespace.monitoring.metadata[0].name
  repository      = "https://grafana-community.github.io/helm-charts"
  chart           = "grafana"
  version         = "15.0.0"
  wait            = true
  timeout         = 900
  atomic          = true
  cleanup_on_fail = true

  values = concat([local.grafana_values], var.ingress_enabled ? [yamlencode({
    ingress = {
      annotations = {
        "alb.ingress.kubernetes.io/inbound-cidrs" = join(",", var.ingress_cidrs)
      }
    }
    "grafana.ini" = {
      security = { cookie_secure = true }
    }
  })] : [])

  set {
    name  = "persistence.enabled"
    value = "false"
  }

  set {
    name  = "readinessProbe.initialDelaySeconds"
    value = "60"
  }
  set {
    name  = "readinessProbe.periodSeconds"
    value = "10"
  }
  set {
    name  = "livenessProbe.initialDelaySeconds"
    value = "90"
  }
  set {
    name  = "livenessProbe.periodSeconds"
    value = "10"
  }

  set {
    name  = "service.type"
    value = "ClusterIP"
  }
  set {
    name  = "service.port"
    value = "80"
  }
  set {
    name  = "service.targetPort"
    value = "3000"
  }

  set {
    name  = "env.AWS_REGION"
    value = var.region
  }

  set {
    name  = "ingress.enabled"
    value = tostring(var.ingress_enabled)
  }
  set {
    name  = "ingress.ingressClassName"
    value = "alb"
  }
  set {
    name  = "ingress.annotations.kubernetes\\.io/ingress\\.class"
    value = "alb"
  }
  set {
    name  = "ingress.annotations.alb\\.ingress\\.kubernetes\\.io/scheme"
    value = "internet-facing"
  }
  set {
    name  = "ingress.annotations.alb\\.ingress\\.kubernetes\\.io/target-type"
    value = "ip"
  }

  set {
    name  = "ingress.annotations.alb\\.ingress\\.kubernetes\\.io/certificate-arn"
    value = var.enable_https ? var.certificate_arn : ""
  }
  set {
    name  = "ingress.annotations.alb\\.ingress\\.kubernetes\\.io/listen-ports"
    value = var.enable_https ? "[{\"HTTPS\":443}]" : "[{\"HTTP\":80}]"
  }

  set {
    name  = "ingress.annotations.alb\\.ingress\\.kubernetes\\.io/backend-protocol"
    value = "HTTP"
  }
  set {
    name  = "ingress.annotations.alb\\.ingress\\.kubernetes\\.io/healthcheck-protocol"
    value = "HTTP"
  }

  set {
    name  = "ingress.annotations.alb\\.ingress\\.kubernetes\\.io/healthcheck-path"
    value = "/api/health"
  }

  set {
    name  = "ingress.path"
    value = "/"
  }
  set {
    name  = "ingress.pathType"
    value = "Prefix"
  }

  set {
    name  = "ingress.hosts[0]"
    value = ""
  }

  lifecycle {
    precondition {
      condition = !var.ingress_enabled || (
        length(var.ingress_cidrs) > 0 && var.enable_https && can(regex("^arn:aws[a-z-]*:acm:[a-z0-9-]+:[0-9]{12}:certificate/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.certificate_arn)) && try(split(":", var.certificate_arn)[3] == var.region, false)
      )
      error_message = "Public Grafana ingress requires trusted IPv4 CIDRs, HTTPS, and a valid ACM certificate ARN in the deployment region."
    }
  }

  depends_on = [
    kubernetes_namespace.monitoring,
  ]
}
