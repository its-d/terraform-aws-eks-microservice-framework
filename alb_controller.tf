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
-------------------------
Helm release: AWS Load Balancer Controller
- Runs in kube-system on Fargate (your Fargate profile has the selector)
- Creates the service account with the dedicated IRSA role annotation
- Variables:
  - region
-------------------------
*/
resource "helm_release" "aws_load_balancer_controller" {
  name       = "aws-load-balancer-controller"
  namespace  = "kube-system"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = "3.6.3"

  atomic          = true # succeed-or-rollback in one shot
  wait            = true # wait for all resources to become ready
  cleanup_on_fail = true # delete created resources if install/upgrade fails
  timeout         = 900  # seconds; be generous on first install
  max_history     = 2    # keep history small to avoid clutter

  values = [yamlencode({
    image = {
      # Multi-architecture index for the chart's controller release.
      tag        = "v3.6.3@sha256:bc9bee8bc5b2b9f69fe914c06ed3ddb24ce9c94e234cf101dff1ec04693a6974"
      pullPolicy = "Always"
    }
    podSecurityContext = { seccompProfile = { type = "RuntimeDefault" } }
    securityContext = {
      capabilities = { drop = ["ALL"] }
      runAsUser    = 65534
      runAsGroup   = 65534
    }
    resources = {
      requests = { cpu = "250m", memory = "512Mi" }
      limits   = { cpu = "250m", memory = "512Mi" }
    }
  })]

  # Required settings
  set {
    name  = "clusterName"
    value = module.eks.cluster_name
  }
  set {
    name  = "region"
    value = var.region
  }
  set {
    name  = "vpcId"
    value = module.vpc.vpc_id
  }

  set {
    name  = "serviceAccount.create"
    value = "true"
  }
  set {
    name  = "serviceAccount.name"
    value = "aws-load-balancer-controller"
  }

  set {
    name  = "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn"
    value = module.iam_irsa.alb_irsa_role_arn
  }

  set {
    name  = "defaultTargetType"
    value = "ip"
  }

  depends_on = [
    module.iam_irsa,
    time_sleep.wait_for_eks
  ]
}
