# ==============================================================================
# File       : modules/state/outputs.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Name of the state bucket.
# Tech Stack : Terraform
# ==============================================================================

output "bucket_name" {
  value = aws_s3_bucket.this.id
}
