# ==============================================================================
# File       : live/00-state/outputs.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Print the bucket name after apply.
# Tech Stack : Terraform
# ==============================================================================

output "state_bucket" {
  value = module.state.bucket_name
}
