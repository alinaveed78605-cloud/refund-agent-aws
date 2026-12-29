# ==============================================================================
# File       : live/10-network/variables.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Settings for the network folder.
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

variable "open_to_world" {
  description = "true = anyone can open the site, false = only this machine"
  type        = bool
  default     = false
}
