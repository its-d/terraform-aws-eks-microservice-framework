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

mock_provider "aws" {}
variables {
  oidc_issuer_url   = "https://oidc.eks.us-east-1.amazonaws.com/id/TEST"
  oidc_provider_arn = "arn:aws:iam::111122223333:oidc-provider/oidc.eks.us-east-1.amazonaws.com/id/TEST"
}
run "irsa_limits_audience_and_service_accounts" {
  command = plan
  module { source = "./modules/iam_irsa" }
  assert {
    condition     = jsondecode(aws_iam_role.alb_irsa.assume_role_policy).Statement[0].Condition.StringEquals["oidc.eks.us-east-1.amazonaws.com/id/TEST:aud"] == "sts.amazonaws.com"
    error_message = "The ALB role must restrict the OIDC audience."
  }
  assert {
    condition     = jsondecode(aws_iam_role.alb_irsa.assume_role_policy).Statement[0].Condition.StringEquals["oidc.eks.us-east-1.amazonaws.com/id/TEST:sub"] == "system:serviceaccount:kube-system:aws-load-balancer-controller"
    error_message = "The ALB role must trust only its controller service account."
  }
  assert {
    condition     = jsondecode(aws_iam_role.grafana_irsa.assume_role_policy).Statement[0].Condition.StringEquals["oidc.eks.us-east-1.amazonaws.com/id/TEST:sub"] == "system:serviceaccount:monitoring:grafana"
    error_message = "The Grafana role must trust only the monitoring Grafana service account."
  }
}
