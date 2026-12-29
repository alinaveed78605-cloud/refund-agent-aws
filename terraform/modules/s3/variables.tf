# ==============================================================================
# File       : modules/s3/variables.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Inputs for the bucket module.
# Tech Stack : Terraform
# ==============================================================================

variable "name" {
  description = "Prefix for the bucket name"
  type        = string
}

variable "purpose" {
  description = "What the bucket holds, used in its name: policy or photos"
  type        = string
}

variable "expire_days" {
  description = "Delete files after this many days, 0 = keep them"
  type        = number
  default     = 0
}

variable "force_destroy" {
  description = "true = destroy removes the bucket even if it holds files"
  type        = bool
  default     = true
}
