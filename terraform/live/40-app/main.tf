# ==============================================================================
# File       : live/40-app/main.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : The running app: way out for private containers, load balancer
#              and containers. Costs money by the hour, so destroy it when it is
#              not needed.
# Tech Stack : Terraform, Amazon ECS on Fargate, ALB, NAT gateway
# Needs      : 10-network, 20-ecr and 30-data applied, images pushed,
#              python3 with boto3 on this machine
# Run        : terraform init -backend-config=../state.config
#              terraform apply
# ==============================================================================

terraform {
  required_version = ">= 1.11.0"

  # bucket and region come from ../state.config
  backend "s3" {
    key = "40-app/terraform.tfstate"
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0"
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

data "aws_caller_identity" "current" {}

# look up what the network folder already built
data "aws_vpc" "this" {
  filter {
    name   = "tag:Name"
    values = ["${var.name}-vpc"]
  }
}

data "aws_subnets" "public" {
  filter {
    name   = "tag:Name"
    values = ["${var.name}-public-*"]
  }
}

data "aws_subnets" "private" {
  filter {
    name   = "tag:Name"
    values = ["${var.name}-private-*"]
  }
}

data "aws_route_table" "private" {
  filter {
    name   = "tag:Name"
    values = ["${var.name}-private-rt"]
  }
}

data "aws_security_group" "this" {
  for_each = toset(["alb", "ui", "api"])

  filter {
    name   = "group-name"
    values = ["${var.name}-${each.key}-sg"]
  }
}

data "aws_ecr_repository" "this" {
  for_each = toset(["agent-api", "agent-ui"])
  name     = each.key
}

# database, bucket and mail details from the data folder
data "terraform_remote_state" "data" {
  backend = "s3"

  config = {
    bucket = local.state_bucket
    key    = "30-data/terraform.tfstate"
    region = var.region
  }
}

locals {
  # same file that terraform init uses, so the name is kept in one place only
  state_bucket = regex("bucket\\s*=\\s*\"([^\"]+)\"", file("${path.module}/../state.config"))[0]

  data     = data.terraform_remote_state.data.outputs
  site_url = "${var.certificate_arn == "" ? "http" : "https"}://${module.alb.dns_name}"
}

module "nat" {
  source = "../../modules/nat"

  name                   = var.name
  public_subnet_id       = sort(data.aws_subnets.public.ids)[0]
  private_route_table_id = data.aws_route_table.private.id
}

module "alb" {
  source = "../../modules/alb"

  name              = var.name
  vpc_id            = data.aws_vpc.this.id
  public_subnet_ids = data.aws_subnets.public.ids
  security_group_id = data.aws_security_group.this["alb"].id
  certificate_arn   = var.certificate_arn
}

module "ecs" {
  source = "../../modules/ecs"

  name       = var.name
  region     = var.region
  account_id = data.aws_caller_identity.current.account_id

  private_subnet_ids    = data.aws_subnets.private.ids
  ui_security_group_id  = data.aws_security_group.this["ui"].id
  api_security_group_id = data.aws_security_group.this["api"].id
  target_group_arn      = module.alb.target_group_arn
  site_url              = local.site_url

  ui_image   = "${data.aws_ecr_repository.this["agent-ui"].repository_url}:${var.image_version}"
  api_image  = "${data.aws_ecr_repository.this["agent-api"].repository_url}:${var.image_version}"
  chat_model = var.chat_model
  copies     = var.copies

  db_address            = local.data.db_address
  db_port               = local.data.db_port
  db_name               = local.data.db_name
  db_admin_user         = local.data.db_user
  db_admin_secret_arn   = local.data.db_secret_arn
  db_app_secret_arn     = local.data.secret_arns["db-app"]
  db_app_secret_version = local.data.secret_versions["db-app"]
  owner_secret_arn      = local.data.secret_arns["owner-page"]
  photo_bucket          = local.data.photo_bucket
  topic_arn             = local.data.topic_arn
  policy_bucket         = local.data.policy_bucket
  policy_key            = local.data.policy_key
  policy_version        = local.data.policy_version

  # containers cannot pull images or reach Bedrock until the way out exists
  depends_on = [module.nat, module.alb]
}
