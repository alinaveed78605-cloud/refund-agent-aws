# ==============================================================================
# File       : modules/sns/variables.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Inputs for the email module.
# Tech Stack : Terraform
# ==============================================================================

variable "name" {
  description = "Prefix for every resource name"
  type        = string
}

variable "owner_email" {
  description = "Address that gets the approval mails"
  type        = string
}
