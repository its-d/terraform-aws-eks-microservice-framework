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
  mock_data "aws_secretsmanager_secret_version" {
    defaults = { secret_string = "fake-test-credential" }
  }
}
mock_provider "helm" {}
mock_provider "kubernetes" {}
variables {
  region                = "us-east-1"
  grafana_irsa_role_arn = "arn:aws:iam::111122223333:role/test-grafana"
  grafana_user_arn      = "arn:aws:secretsmanager:us-east-1:111122223333:secret:test-user"
  grafana_pwd_arn       = "arn:aws:secretsmanager:us-east-1:111122223333:secret:test-password"
}
run "grafana_has_no_public_ingress_by_default" {
  command = plan
  module { source = "./modules/grafana" }
  assert {
    condition     = one([for setting in helm_release.grafana.set : setting.value if setting.name == "ingress.enabled"]) == "false"
    error_message = "Grafana must not expose public ingress by default."
  }
}

run "reject_plaintext_public_ingress" {
  command = plan
  module { source = "./modules/grafana" }
  variables {
    ingress_enabled = true
    ingress_cidrs   = ["203.0.113.10/32"]
  }
  expect_failures = [helm_release.grafana]
}
run "reject_wrong_region_certificate" {
  command = plan
  module { source = "./modules/grafana" }
  variables {
    ingress_enabled = true
    ingress_cidrs   = ["203.0.113.10/32", "198.51.100.0/24"]
    enable_https    = true
    certificate_arn = "arn:aws:acm:us-west-2:111122223333:certificate/11111111-2222-3333-4444-555555555555"
  }
  expect_failures = [helm_release.grafana]
}
run "explicit_tls_ingress_plans" {
  command = plan
  module { source = "./modules/grafana" }
  variables {
    ingress_enabled = true
    ingress_cidrs   = ["203.0.113.10/32", "198.51.100.0/24"]
    enable_https    = true
    certificate_arn = "arn:aws:acm:us-east-1:111122223333:certificate/11111111-2222-3333-4444-555555555555"
  }
  assert {
    condition     = one([for setting in helm_release.grafana.set : setting.value if setting.name == "ingress.annotations.alb\\.ingress\\.kubernetes\\.io/listen-ports"]) == "[{\"HTTPS\":443}]"
    error_message = "Explicit public ingress must expose HTTPS only."
  }
  assert {
    condition = (
      yamldecode(helm_release.grafana.values[1]).ingress.annotations["alb.ingress.kubernetes.io/inbound-cidrs"] == "203.0.113.10/32,198.51.100.0/24" &&
      yamldecode(helm_release.grafana.values[1])["grafana.ini"].security.cookie_secure
    )
    error_message = "Public HTTPS must render the exact trusted CIDRs and secure session cookies."
  }
  assert {
    condition     = one([for setting in helm_release.grafana.set : setting.value if setting.name == "service.type"]) == "ClusterIP"
    error_message = "Grafana must not independently expose a public service."
  }
  assert {
    condition = (
      length(helm_release.grafana.set_sensitive) == 0 &&
      !strcontains(join("\n", helm_release.grafana.values), "fake-test-credential") &&
      yamldecode(helm_release.grafana.values[0]).env.GF_SECURITY_ADMIN_PASSWORD == "$__file{/run/grafana-admin/admin-password}" &&
      yamldecode(helm_release.grafana.values[0]).admin.existingSecret == kubernetes_secret_v1.grafana_admin.metadata[0].name
    )
    error_message = "Grafana must reference a mounted admin Secret without passing credentials to Helm."
  }
}

run "reject_empty_alb_allowlist" {
  command = plan
  module { source = "./modules/grafana" }
  variables {
    ingress_enabled = true
    enable_https    = true
    certificate_arn = "arn:aws:acm:us-east-1:111122223333:certificate/11111111-2222-3333-4444-555555555555"
  }
  expect_failures = [helm_release.grafana]
}

run "reject_world_open_alb_allowlist" {
  command = plan
  module { source = "./modules/grafana" }
  variables {
    ingress_enabled = true
    ingress_cidrs   = ["203.0.113.10/0"]
    enable_https    = true
    certificate_arn = "arn:aws:acm:us-east-1:111122223333:certificate/11111111-2222-3333-4444-555555555555"
  }
  expect_failures = [var.ingress_cidrs]
}

run "reject_malformed_certificate_identifier" {
  command = plan
  module { source = "./modules/grafana" }
  variables {
    ingress_enabled = true
    ingress_cidrs   = ["203.0.113.10/32", "198.51.100.0/24"]
    enable_https    = true
    certificate_arn = "arn:aws:acm:us-east-1:111122223333:certificate/------------------------------------"
  }
  expect_failures = [helm_release.grafana]
}
