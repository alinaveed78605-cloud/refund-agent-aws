# ==============================================================================
# File       : modules/ecs/variables.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Inputs for the containers module.
# Tech Stack : Terraform
# ==============================================================================

variable "name" {
  description = "Prefix for every resource name"
  type        = string
}

variable "region" {
  description = "AWS region"
  type        = string
}

variable "account_id" {
  description = "AWS account number"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnets the containers run in"
  type        = list(string)
}

variable "ui_security_group_id" {
  description = "Firewall for the web pages"
  type        = string
}

variable "api_security_group_id" {
  description = "Firewall for the agent and the loader"
  type        = string
}

variable "target_group_arn" {
  description = "Load balancer target group for the web pages"
  type        = string
}

variable "site_url" {
  description = "Public address of the site, used in the mail to the owner"
  type        = string
}

variable "ui_image" {
  description = "Web page image with its version"
  type        = string
}

variable "api_image" {
  description = "Agent image with its version"
  type        = string
}

variable "chat_model" {
  description = "Bedrock model that reads and writes messages, with the us. prefix"
  type        = string
}

variable "copies" {
  description = "How many copies of each container to keep running"
  type        = number
  default     = 2
}

variable "log_days" {
  description = "How many days to keep logs"
  type        = number
  default     = 7
}

variable "db_address" {
  description = "Database host name"
  type        = string
}

variable "db_port" {
  description = "Database port"
  type        = number
}

variable "db_name" {
  description = "Database name"
  type        = string
}

variable "db_admin_user" {
  description = "Main database user, only for the loader"
  type        = string
}

variable "db_admin_secret_arn" {
  description = "Secret with the password of the main user"
  type        = string
}

variable "db_app_user" {
  description = "Limited database user of the agent"
  type        = string
  default     = "refund_app"
}

variable "db_app_secret_arn" {
  description = "Secret with the password of the limited user"
  type        = string
}

variable "db_app_secret_version" {
  description = "Changes when the limited user gets a new password"
  type        = string
}

variable "owner_secret_arn" {
  description = "Secret with the password of the approval page"
  type        = string
}

variable "photo_bucket" {
  description = "Bucket for customer photos"
  type        = string
}

variable "topic_arn" {
  description = "Topic that emails the shop owner"
  type        = string
}

variable "policy_bucket" {
  description = "Bucket with the shop policy"
  type        = string
}

variable "policy_key" {
  description = "File name of the policy in the bucket"
  type        = string
}

variable "policy_version" {
  description = "Changes when the policy text changes"
  type        = string
}
