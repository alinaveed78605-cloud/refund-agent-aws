# ==============================================================================
# File       : modules/secrets/main.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Creates random passwords and keeps them in Secrets Manager.
#              They are never written to the code or to the Terraform state.
# Tech Stack : Terraform, AWS Secrets Manager
# ==============================================================================

# made up fresh in memory, Terraform does not save it anywhere
ephemeral "random_password" "this" {
  for_each = var.secrets

  length  = 24
  special = false
}

resource "aws_secretsmanager_secret" "this" {
  for_each = var.secrets

  name        = "${var.name}/${each.key}"
  description = each.value

  # 0 = really gone after destroy, so the same name can be used again
  recovery_window_in_days = var.recovery_days

  tags = { Name = "${var.name}-${each.key}" }
}

# _wo means write only: AWS gets the password, the state file does not
resource "aws_secretsmanager_secret_version" "this" {
  for_each = var.secrets

  secret_id                = aws_secretsmanager_secret.this[each.key].id
  secret_string_wo         = ephemeral.random_password.this[each.key].result
  secret_string_wo_version = var.password_version
}
