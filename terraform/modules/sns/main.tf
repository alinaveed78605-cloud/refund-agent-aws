# ==============================================================================
# File       : modules/sns/main.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Emails the shop owner when a refund is waiting for an answer.
# Tech Stack : Terraform, Amazon SNS
# ==============================================================================

resource "aws_sns_topic" "this" {
  name = "${var.name}-owner"

  tags = { Name = "${var.name}-owner" }
}

# AWS sends a mail with a confirm link first; no alerts arrive until it is clicked
resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.this.arn
  protocol  = "email"
  endpoint  = var.owner_email
}
