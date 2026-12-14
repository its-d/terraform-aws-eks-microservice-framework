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

variable "region" {
  type        = string
  description = "The AWS region where the resources are deployed."

}

variable "certificate_arn" {
  type        = string
  description = "ACM certificate ARN for Grafana HTTPS. Empty when enable_https is false."
  default     = ""
}

variable "grafana_irsa_role_arn" {
  type        = string
  description = "IRSA role ARN for Grafana to access CloudWatch."
}

variable "enable_https" {
  type    = bool
  default = false
}

variable "grafana_user_arn" {
  description = "ARN of the secret storing the Grafana admin username"
  type        = string
}

variable "grafana_pwd_arn" {
  description = "ARN of the secret storing the Grafana admin password"
  type        = string
}

variable "ingress_enabled" {
  description = "Enable public ALB ingress only with valid HTTPS configuration."
  type        = bool
  default     = false
}

variable "ingress_cidrs" {
  description = "Trusted IPv4 source CIDRs for the optional Grafana ALB."
  type        = list(string)
  default     = []

  validation {
    condition = alltrue([
      for cidr in var.ingress_cidrs :
      can(cidrnetmask(cidr)) && try(tonumber(split("/", cidr)[1]) > 0, false)
    ])
    error_message = "Grafana ingress CIDRs must be valid IPv4 CIDRs with a prefix length greater than zero."
  }
}
