# ==============================================================================
# File       : modules/sns/outputs.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Topic the agent sends its messages to.
# Tech Stack : Terraform
# ==============================================================================

output "topic_arn" {
  value = aws_sns_topic.this.arn
}
