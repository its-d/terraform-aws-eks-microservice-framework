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

mock_provider "aws" {
  mock_data "aws_eks_cluster" {
    defaults = {
      endpoint              = "https://eks.example.invalid"
      certificate_authority = [{ data = "dGVzdC1jYQ==" }]
    }
  }
  mock_data "aws_eks_cluster_auth" {
    defaults = { token = "fake-test-token" }
  }
}
mock_provider "helm" {}
mock_provider "kubernetes" {}
mock_provider "time" {}

override_module {
  target = module.eks
  outputs = {
    cluster_name              = "test-eks-cluster"
    oidc_issuer_url           = "https://oidc.eks.us-east-1.amazonaws.com/id/TEST"
    oidc_provider_arn         = "arn:aws:iam::111122223333:oidc-provider/oidc.eks.us-east-1.amazonaws.com/id/TEST"
    cluster_security_group_id = "sg-0123456789abcdef0"
    cluster_endpoint          = "https://eks.example.invalid"
  }
}
override_module {
  target = module.vpc
  outputs = {
    vpc_id             = "vpc-0123456789abcdef0"
    private_subnet_ids = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
  }
}
override_module {
  target = module.iam
  outputs = {
    cluster_role_arn       = "arn:aws:iam::111122223333:role/test-cluster"
    pod_execution_role_arn = "arn:aws:iam::111122223333:role/test-pods"
  }
}
override_module {
  target = module.iam_irsa
  outputs = {
    alb_irsa_role_arn     = "arn:aws:iam::111122223333:role/test-alb"
    grafana_irsa_role_arn = "arn:aws:iam::111122223333:role/test-grafana"
  }
}
variables {
  region              = "us-east-1"
  identifier          = "test"
  public_access_cidrs = ["203.0.113.10/32"]
}
run "explicit_api_cidr_plans" {
  command = plan
  assert {
    condition     = output.cluster_name == "test-eks-cluster"
    error_message = "The root must retain the expected cluster contract."
  }
}
run "reject_world_open_api" {
  command = plan
  variables { public_access_cidrs = ["0.0.0.0/0"] }
  expect_failures = [var.public_access_cidrs]
}
run "reject_empty_api_cidrs" {
  command = plan
  variables { public_access_cidrs = [] }
  expect_failures = [var.public_access_cidrs]
}
run "reject_invalid_api_cidr" {
  command = plan
  variables { public_access_cidrs = ["not-a-cidr"] }
  expect_failures = [var.public_access_cidrs]
}

run "reject_partial_grafana_credentials" {
  command = plan
  variables { grafana_admin_user_arn = "arn:aws:secretsmanager:us-east-1:111122223333:secret:test-user" }
  expect_failures = [terraform_data.grafana_configuration]
}
run "reject_public_ingress_without_grafana" {
  command = plan
  variables { grafana_ingress_enabled = true }
  expect_failures = [terraform_data.grafana_configuration]
}
run "reject_ipv6_world_open_api" {
  command = plan
  variables { public_access_cidrs = ["::/0"] }
  expect_failures = [var.public_access_cidrs]
}

run "reject_noncanonical_world_open_api" {
  command = plan
  variables { public_access_cidrs = ["203.0.113.10/0"] }
  expect_failures = [var.public_access_cidrs]
}
run "reject_noncanonical_ipv6_world_open_api" {
  command = plan
  variables { public_access_cidrs = ["2001:db8::1/0"] }
  expect_failures = [var.public_access_cidrs]
}
