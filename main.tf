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
Terraform Settings
-------------------------
*/
terraform {
  required_version = ">= 1.7.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.95"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.13"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.29"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.11"
    }
  }

  backend "s3" {}
}

# Wait for EKS cluster and CoreDNS to be ready before Helm releases
resource "time_sleep" "wait_for_eks" {
  create_duration = "180s"

  depends_on = [module.eks]
}

data "aws_eks_cluster" "eks" {
  name       = module.eks.cluster_name
  depends_on = [module.eks]
}

data "aws_eks_cluster_auth" "eks" {
  name       = module.eks.cluster_name
  depends_on = [module.eks]
}

provider "kubernetes" {
  host                   = data.aws_eks_cluster.eks.endpoint
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.eks.certificate_authority[0].data)
  token                  = data.aws_eks_cluster_auth.eks.token
}

provider "helm" {
  kubernetes {
    host                   = data.aws_eks_cluster.eks.endpoint
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.eks.certificate_authority[0].data)
    token                  = data.aws_eks_cluster_auth.eks.token
  }
}

provider "aws" {
  region = var.region
}

/*
-------------------------
Setting Resource Tag Variables
-------------------------
*/
locals {
  common_tags = {
    Identifier  = var.identifier
    Environment = var.environment
    Owner       = var.owner != "" ? var.owner : "terraform"
  }
}

/*
-------------------------
Module responsible for EKS configuration
and Fargate Profile setup
-------------------------
*/
module "eks" {
  source                 = "./modules/eks/"
  identifier             = var.identifier
  vpc_id                 = module.vpc.vpc_id
  common_tags            = local.common_tags
  private_subnet_ids     = module.vpc.private_subnet_ids
  cluster_role_arn       = module.iam.cluster_role_arn
  pod_execution_role_arn = module.iam.pod_execution_role_arn
  public_access_cidrs    = var.public_access_cidrs
  kubernetes_version     = var.kubernetes_version
  depends_on             = [module.vpc]
}

/*
-------------------------
Module responsible for Cluster
and Pod execution role
-------------------------
*/
module "iam" {
  source      = "./modules/iam"
  identifier  = var.identifier
  common_tags = local.common_tags
}

/*
-------------------------
Module responsible for IAM Roles
for Service Accounts (IRSA)
-------------------------
*/
module "iam_irsa" {
  source            = "./modules/iam_irsa"
  common_tags       = local.common_tags
  oidc_issuer_url   = module.eks.oidc_issuer_url
  oidc_provider_arn = module.eks.oidc_provider_arn
  depends_on        = [module.eks]
}

/*
-------------------------
Module responsible for Grafana deployment
-------------------------
*/
module "grafana" {
  count                 = var.grafana_admin_user_arn != "" && var.grafana_admin_pwd_arn != "" ? 1 : 0
  source                = "./modules/grafana"
  region                = var.region
  enable_https          = var.enable_https
  ingress_enabled       = var.grafana_ingress_enabled
  ingress_cidrs         = var.grafana_ingress_cidrs
  grafana_user_arn      = var.grafana_admin_user_arn
  grafana_pwd_arn       = var.grafana_admin_pwd_arn
  certificate_arn       = var.certificate_arn
  grafana_irsa_role_arn = module.iam_irsa.grafana_irsa_role_arn
  depends_on = [
    helm_release.aws_load_balancer_controller
  ]
}

/*
-------------------------
Module responsible for VPC creation
-------------------------
*/
module "vpc" {
  source      = "./modules/vpc"
  environment = var.environment
  identifier  = var.identifier
  common_tags = local.common_tags
}

# Validate the root contract even when Grafana is disabled by missing secret ARNs.
resource "terraform_data" "grafana_configuration" {
  lifecycle {
    precondition {
      condition     = (var.grafana_admin_user_arn == "") == (var.grafana_admin_pwd_arn == "")
      error_message = "Set both Grafana secret ARNs, or leave both empty to disable Grafana."
    }
    precondition {
      condition = !var.grafana_ingress_enabled || (
        var.grafana_admin_user_arn != "" && var.grafana_admin_pwd_arn != "" && var.enable_https &&
        can(regex("^arn:aws[a-z-]*:acm:[a-z0-9-]+:[0-9]{12}:certificate/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.certificate_arn)) && try(split(":", var.certificate_arn)[3] == var.region, false)
      )
      error_message = "Public Grafana ingress requires both secret ARNs, enable_https=true, and an ACM certificate ARN in the deployment region."
    }
  }
}
