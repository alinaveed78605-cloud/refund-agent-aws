# ==============================================================================
# File       : live/00-state/variables.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Settings for the state folder.
# Tech Stack : Terraform
# ==============================================================================

variable "region" {
  description = "AWS region to build in"
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Prefix for every resource name"
  type        = string
  default     = "refund-agent"
}
