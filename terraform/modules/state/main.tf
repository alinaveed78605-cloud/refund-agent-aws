# ==============================================================================
# File       : modules/state/main.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Private, encrypted bucket that remembers what Terraform has
#              built, so it is not kept only on one laptop.
# Tech Stack : Terraform, Amazon S3
# ==============================================================================

# bucket names are shared by all of AWS, so let AWS add a unique ending
resource "aws_s3_bucket" "this" {
  bucket_prefix = "${var.name}-state-"

  tags = { Name = "${var.name}-state" }
}

# state files hold private details, so this bucket can never be public
resource "aws_s3_bucket_public_access_block" "this" {
  bucket                  = aws_s3_bucket.this.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# keep old versions, so a damaged state file can be rolled back
resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = "Enabled"
  }
}
