# ==============================================================================
# File       : modules/state/variables.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Inputs for the state bucket module.
# Tech Stack : Terraform
# ==============================================================================

variable "name" {
  description = "Prefix for the bucket name"
  type        = string
}
