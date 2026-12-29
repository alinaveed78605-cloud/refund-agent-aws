# ==============================================================================
# File       : live/30-data/main.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Database, passwords, buckets and the owner email. Kept apart
#              from the app, so the app can be rebuilt without losing data.
# Tech Stack : Terraform, Amazon RDS for PostgreSQL, Secrets Manager, S3, SNS
# Needs      : live/10-network applied; owner.auto.tfvars in this folder with
#              owner_email = "..." (not in Git)
# Run        : terraform init -backend-config=../state.config
#              terraform apply
# ==============================================================================

terraform {
  required_version = ">= 1.11.0"

  # bucket and region come from ../state.config
  backend "s3" {
    key = "30-data/terraform.tfstate"
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.7"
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

# look up what the network folder already built
data "aws_subnets" "private" {
  filter {
    name   = "tag:Name"
    values = ["${var.name}-private-*"]
  }
}

data "aws_security_group" "db" {
  filter {
    name   = "group-name"
    values = ["${var.name}-db-sg"]
  }
}

module "rds" {
  source = "../../modules/rds"

  name                = var.name
  subnet_ids          = data.aws_subnets.private.ids
  security_group_id   = data.aws_security_group.db.id
  db_name             = "refunds"
  db_user             = "refund_admin"
  multi_az            = var.multi_az
  deletion_protection = var.deletion_protection
}

# the admin password is made by RDS itself, these two are extra
module "secrets" {
  source = "../../modules/secrets"

  name = var.name
  secrets = {
    db-app     = "Password of refund_app, the limited database login of the agent"
    owner-page = "Password the shop owner types on the approval page"
  }
}

module "policy_bucket" {
  source = "../../modules/s3"

  name    = var.name
  purpose = "policy"
}

# customer photos are deleted after some time
module "photo_bucket" {
  source = "../../modules/s3"

  name        = var.name
  purpose     = "photos"
  expire_days = var.keep_photos_days
}

module "sns" {
  source = "../../modules/sns"

  name        = var.name
  owner_email = var.owner_email
}

locals {
  policy_file = "${path.module}/../../../app/agent-api/shop_policy.txt"
}

# upload the policy; a changed file is uploaded again on the next apply
resource "aws_s3_object" "policy" {
  bucket       = module.policy_bucket.bucket_name
  key          = "shop_policy.txt"
  source       = local.policy_file
  source_hash  = filemd5(local.policy_file)
  content_type = "text/plain; charset=utf-8"

  depends_on = [module.policy_bucket]
}
