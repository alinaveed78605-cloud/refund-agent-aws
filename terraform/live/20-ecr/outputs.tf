# ==============================================================================
# File       : live/20-ecr/outputs.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Print the repository addresses after apply.
# Tech Stack : Terraform
# ==============================================================================

output "repository_urls" {
  value = module.ecr.repository_urls
}
