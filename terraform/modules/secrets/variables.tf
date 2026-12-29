# ==============================================================================
# File       : modules/secrets/variables.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Inputs for the secrets module.
# Tech Stack : Terraform
# ==============================================================================

variable "name" {
  description = "Prefix for every resource name"
  type        = string
}

variable "secrets" {
  description = "Secret name and a short text on what it is for"
  type        = map(string)
}

variable "password_version" {
  description = "Raise this number to create new passwords"
  type        = number
  default     = 1
}

variable "recovery_days" {
  description = "Days a deleted secret can be restored, 0 = delete at once"
  type        = number
  default     = 0
}
