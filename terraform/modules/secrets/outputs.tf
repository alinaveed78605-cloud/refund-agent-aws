# ==============================================================================
# File       : modules/secrets/outputs.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Where the passwords live, not the passwords themselves.
# Tech Stack : Terraform
# ==============================================================================

output "arns" {
  value = { for key, secret in aws_secretsmanager_secret.this : key => secret.arn }
}

# changes when new passwords are created
output "version_ids" {
  value = { for key, version in aws_secretsmanager_secret_version.this : key => version.version_id }
}
