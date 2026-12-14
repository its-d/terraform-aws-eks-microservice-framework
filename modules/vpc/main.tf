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
* Module: VPC
* Description: Creates a VPC with public and private subnets across two AZs.
* AZs are derived from region when not explicitly provided.
-------------------------
*/
data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  azs = length(var.azs) > 0 ? var.azs : slice(data.aws_availability_zones.available.names, 0, 2)
}

module "vpc" {
  # Upstream v5.21.0, pinned to an immutable source revision.
  source = "git::https://github.com/terraform-aws-modules/terraform-aws-vpc.git?ref=7c1f791efd61f326ed6102d564d1a65d1eceedf0"

  name = "${var.identifier}-${var.environment}-vpc"
  cidr = var.cidr

  azs = local.azs

  # 2 public + 2 private subnets (derived from cidr)
  public_subnets  = [cidrsubnet(var.cidr, 8, 0), cidrsubnet(var.cidr, 8, 1)]
  private_subnets = [cidrsubnet(var.cidr, 8, 100), cidrsubnet(var.cidr, 8, 101)]

  # Basics you almost always want
  enable_dns_support      = true
  enable_dns_hostnames    = true
  map_public_ip_on_launch = true

  # NAT for private subnets (cost-friendly single NAT)
  enable_nat_gateway = true
  single_nat_gateway = true

  # Helpful tags on subnets
  public_subnet_tags = {
    "kubernetes.io/role/elb"                              = "1"
    "kubernetes.io/cluster/${var.identifier}-eks-cluster" = "shared"
  }
  private_subnet_tags = {
    "kubernetes.io/role/internal-elb"                     = "1"
    "kubernetes.io/cluster/${var.identifier}-eks-cluster" = "shared"
  }


  tags = var.common_tags
}
