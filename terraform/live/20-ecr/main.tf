# ==============================================================================
# File       : live/20-ecr/main.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Builds the private image stores for the refund agent.
#              Costs a few cents a month for the stored images.
# Tech Stack : Terraform, Amazon ECR
# Needs      : live/00-state applied
# Run        : terraform init -backend-config=../state.config
#              terraform apply
# ==============================================================================

terraform {
  required_version = ">= 1.10.0"

  # bucket and region come from ../state.config
  backend "s3" {
    key = "20-ecr/terraform.tfstate"
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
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

module "ecr" {
  source = "../../modules/ecr"

  repo_names = var.repo_names
}
