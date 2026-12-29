# ==============================================================================
# File       : live/30-data/variables.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Settings for the data folder.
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

variable "owner_email" {
  description = "Shop owner, gets a mail when a refund needs an answer"
  type        = string

  validation {
    condition     = can(regex("^[^@ ]+@[^@ ]+\\.[^@ ]+$", var.owner_email))
    error_message = "owner_email must be a valid email address."
  }
}

variable "keep_photos_days" {
  description = "Delete customer photos after this many days"
  type        = number
  default     = 90
}

variable "multi_az" {
  description = "true = standby database in a second zone"
  type        = bool
  default     = false
}

variable "deletion_protection" {
  description = "true = block deletes and take a last snapshot"
  type        = bool
  default     = false
}
