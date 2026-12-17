data "aws_caller_identity" "current" {}

# Bucket names are global: prefix + account id keeps the name unique.
resource "aws_s3_bucket" "files" {
  bucket        = "${var.prefix}-files-${data.aws_caller_identity.current.account_id}"
  force_destroy = true # lab project: terraform destroy must work with objects inside
  tags          = { Name = "${var.prefix}-files" }
}

resource "aws_s3_bucket_public_access_block" "files" {
  bucket                  = aws_s3_bucket.files.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "files" {
  bucket = aws_s3_bucket.files.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "files" {
  bucket = aws_s3_bucket.files.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_ownership_controls" "files" {
  bucket = aws_s3_bucket.files.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Only TLS requests are accepted.
data "aws_iam_policy_document" "tls_only" {
  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.files.arn,
      "${aws_s3_bucket.files.arn}/*",
    ]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "files" {
  bucket     = aws_s3_bucket.files.id
  policy     = data.aws_iam_policy_document.tls_only.json
  depends_on = [aws_s3_bucket_public_access_block.files]
}

resource "aws_s3_bucket_lifecycle_configuration" "files" {
  bucket     = aws_s3_bucket.files.id
  depends_on = [aws_s3_bucket_versioning.files]

  # Old versions of any object are removed after the variant's retention.
  rule {
    id     = "expire-noncurrent-versions"
    status = "Enabled"
    filter {}

    noncurrent_version_expiration {
      noncurrent_days = var.backup_retention_days
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  # Logical backups (pg_dump) live exactly as long as the retention.
  rule {
    id     = "expire-db-backups"
    status = "Enabled"
    filter {
      prefix = "db-backups/"
    }

    expiration {
      days = var.backup_retention_days
    }
  }

  # Old attachments move to a cheaper storage class.
  rule {
    id     = "attachments-to-standard-ia"
    status = "Enabled"
    filter {
      prefix = "attachments/"
    }

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }
  }
}
