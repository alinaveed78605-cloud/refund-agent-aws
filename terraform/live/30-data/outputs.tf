# ==============================================================================
# File       : live/30-data/outputs.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Values the app folder reads. Addresses with the account number
#              in them are hidden on screen.
# Tech Stack : Terraform
# ==============================================================================

output "db_address" {
  value = module.rds.address
}

output "db_port" {
  value = module.rds.port
}

output "db_name" {
  value = module.rds.db_name
}

output "db_user" {
  value = module.rds.db_user
}

output "db_secret_arn" {
  value     = module.rds.secret_arn
  sensitive = true
}

output "secret_arns" {
  value     = module.secrets.arns
  sensitive = true
}

output "secret_versions" {
  value = module.secrets.version_ids
}

output "topic_arn" {
  value     = module.sns.topic_arn
  sensitive = true
}

output "photo_bucket" {
  value = module.photo_bucket.bucket_name
}

output "policy_bucket" {
  value = module.policy_bucket.bucket_name
}

output "policy_key" {
  value = aws_s3_object.policy.key
}

# changes whenever the policy text changes
output "policy_version" {
  value = aws_s3_object.policy.source_hash
}
