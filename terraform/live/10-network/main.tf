# ==============================================================================
# File       : live/10-network/main.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Builds the network and firewalls for the refund agent. Free to
#              keep running; every later folder sits on top of it.
# Tech Stack : Terraform, AWS VPC, security groups
# Needs      : live/00-state applied
# Run        : terraform init -backend-config=../state.config
#              terraform apply
# ==============================================================================

terraform {
  required_version = ">= 1.10.0"

  # bucket and region come from ../state.config
  backend "s3" {
    key = "10-network/terraform.tfstate"
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    http = {
      source  = "hashicorp/http"
      version = ">= 3.0"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = var.name
      ManagedBy = "terraform"
    }
  }
}

# the public address this machine is coming from
data "http" "my_ip" {
  url = "https://checkip.amazonaws.com"
}

locals {
  my_ip_cidr    = "${chomp(data.http.my_ip.response_body)}/32"
  allowed_cidrs = var.open_to_world ? ["0.0.0.0/0"] : [local.my_ip_cidr]
}

module "network" {
  source = "../../modules/network"

  name                 = var.name
  vpc_cidr             = "10.30.0.0/16"
  azs                  = ["us-east-1a", "us-east-1b"]
  public_subnet_cidrs  = ["10.30.1.0/24", "10.30.2.0/24"]
  private_subnet_cidrs = ["10.30.11.0/24", "10.30.12.0/24"]
}

module "security" {
  source = "../../modules/security"

  name          = var.name
  vpc_id        = module.network.vpc_id
  allowed_cidrs = local.allowed_cidrs
}
