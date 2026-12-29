# ==============================================================================
# File       : modules/security/outputs.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Firewall IDs, one per layer.
# Tech Stack : Terraform
# ==============================================================================

output "sg_ids" {
  value = {
    alb = aws_security_group.alb.id
    ui  = aws_security_group.ui.id
    api = aws_security_group.api.id
    db  = aws_security_group.db.id
  }
}
