# ==============================================================================
# File       : modules/s3/main.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Private, encrypted bucket. Used once for the shop policy and once
#              for the photos customers send with a refund request.
# Tech Stack : Terraform, Amazon S3
# ==============================================================================

# bucket names are shared by all of AWS, so let AWS add a unique ending
resource "aws_s3_bucket" "this" {
  bucket_prefix = "${var.name}-${var.purpose}-"
  force_destroy = var.force_destroy

  tags = { Name = "${var.name}-${var.purpose}" }
}

# nothing in this bucket can ever be made public
resource "aws_s3_bucket_public_access_block" "this" {
  bucket                  = aws_s3_bucket.this.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# keep old versions, so a bad upload can be undone
resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = "Enabled"
  }
}

# customer photos are personal, so don't keep them longer than needed
resource "aws_s3_bucket_lifecycle_configuration" "this" {
  count  = var.expire_days > 0 ? 1 : 0
  bucket = aws_s3_bucket.this.id

  rule {
    id     = "delete-old-files"
    status = "Enabled"
    filter {}

    expiration {
      days = var.expire_days
    }

    noncurrent_version_expiration {
      noncurrent_days = 1
    }
  }

  depends_on = [aws_s3_bucket_versioning.this]
}
