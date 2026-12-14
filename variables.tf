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
  description = "AWS region (e.g., us-east-1)."
}

variable "environment" {
  type        = string
  description = "Environment name (e.g., dev, staging, prod)."
  default     = "dev"
}

variable "owner" {
  type        = string
  description = "Owner tag for resources."
  default     = ""
}

variable "identifier" {
  type        = string
  description = "Short prefix for resource names (e.g., myapp, sample)."
}

variable "public_access_cidrs" {
  type        = list(string)
  description = "Explicit non-world-open CIDRs allowed to reach the public EKS API."

  validation {
    condition = length(var.public_access_cidrs) > 0 && alltrue([
      for cidr in var.public_access_cidrs : can(cidrhost(cidr, 0)) && try(tonumber(split("/", cidr)[1]) > 0, false)
    ])
    error_message = "Provide at least one valid API CIDR; world-open 0.0.0.0/0 and ::/0 are not allowed."
  }
}

variable "grafana_admin_user_arn" {
  type        = string
  description = "ARN of the Secrets Manager secret storing the Grafana admin username. Configure explicitly; make plan never creates secrets."
  default     = ""
}

variable "grafana_admin_pwd_arn" {
  type        = string
  description = "ARN of the Secrets Manager secret storing the Grafana admin password. Configure explicitly; make plan never creates secrets."
  default     = ""
}

variable "enable_https" {
  type        = bool
  description = "Enable HTTPS for Grafana ALB. Requires certificate_arn."
  default     = false
}

variable "certificate_arn" {
  type        = string
  description = "ACM certificate ARN for Grafana HTTPS. Required when enable_https is true."
  default     = ""
}

# tflint-ignore: terraform_unused_declarations
variable "self_signed_certificate_arn" {
  type        = string
  description = "Deprecated: use certificate_arn. Kept for tfvars compatibility."
  default     = ""
}

variable "grafana_ingress_enabled" {
  description = "Explicitly enable public Grafana ALB ingress. Requires HTTPS and an ACM certificate."
  type        = bool
  default     = false
}

variable "kubernetes_version" {
  description = "EKS minor version. Upgrade existing clusters one minor version at a time."
  type        = string
  default     = "1.35"

  validation {
    condition     = can(regex("^1\\.[0-9]+$", var.kubernetes_version))
    error_message = "Use an EKS minor version such as 1.35. Verify its AWS support lifecycle before deployment."
  }
}

variable "grafana_ingress_cidrs" {
  description = "Trusted IPv4 source CIDRs for the optional Grafana ALB."
  type        = list(string)
  default     = []
}
