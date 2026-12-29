# ==============================================================================
# File       : live/00-state/main.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Builds the bucket that holds the state of every other folder.
#              Run it once, before anything else.
# Tech Stack : Terraform, Amazon S3
# Needs      : aws configure done, Terraform installed
# Run        : terraform init && terraform apply
# ==============================================================================

terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    local = {
      source  = "hashicorp/local"
      version = ">= 2.0"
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

module "state" {
  source = "../../modules/state"

  name = var.name
}

# the other folders read the bucket name from this file; it stays out of Git
resource "local_file" "backend" {
  filename        = "${path.module}/../state.config"
  file_permission = "0644"
  content         = <<-EOT
    bucket       = "${module.state.bucket_name}"
    region       = "${var.region}"
    use_lockfile = true
  EOT
}
