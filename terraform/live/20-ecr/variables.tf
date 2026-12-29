# ==============================================================================
# File       : live/20-ecr/variables.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Settings for the image store folder.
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

variable "repo_names" {
  description = "Images that need a repository"
  type        = list(string)
  default     = ["agent-api", "agent-ui"]
}
