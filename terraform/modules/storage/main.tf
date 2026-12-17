data "aws_caller_identity" "current" {}

locals {
  bucket_name_plain = "${var.prefix}-files-${data.aws_caller_identity.current.account_id}"
  # Taking the name from the null_resource makes every other resource wait for the bucket.
  bucket_name = null_resource.bucket.triggers.name
  bucket_arn  = "arn:aws:s3:::${local.bucket_name}"
}

# Learner Lab SCP denies s3:GetBucketObjectLockConfiguration, which the provider
# calls when it reads aws_s3_bucket. The bucket is therefore created with the CLI.
resource "null_resource" "bucket" {
  triggers = {
    name   = local.bucket_name_plain
    region = "us-east-1"
  }

  provisioner "local-exec" {
    command = <<-EOT
      aws s3api head-bucket --bucket ${self.triggers.name} 2>/dev/null || \
      aws s3api create-bucket --bucket ${self.triggers.name} --region ${self.triggers.region}
      aws s3api put-bucket-tagging --bucket ${self.triggers.name} \
        --tagging 'TagSet=[{Key=Project,Value=${var.prefix}}]'
    EOT
  }

  # force_destroy equivalent: remove every version and delete marker first.
  provisioner "local-exec" {
    when       = destroy
    on_failure = continue
    command    = <<-EOT
      b=${self.triggers.name}
      aws s3api list-object-versions --bucket $b --query 'Versions[].[Key,VersionId]' --output text | \
        while read k v; do [ "$k" != "None" ] && aws s3api delete-object --bucket $b --key "$k" --version-id "$v" >/dev/null; done
      aws s3api list-object-versions --bucket $b --query 'DeleteMarkers[].[Key,VersionId]' --output text | \
        while read k v; do [ "$k" != "None" ] && aws s3api delete-object --bucket $b --key "$k" --version-id "$v" >/dev/null; done
      aws s3api delete-bucket --bucket $b
    EOT
  }
}

resource "aws_s3_bucket_public_access_block" "files" {
  bucket                  = local.bucket_name
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "files" {
  bucket = local.bucket_name
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "files" {
  bucket = local.bucket_name
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_ownership_controls" "files" {
  bucket = local.bucket_name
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
      local.bucket_arn,
      "${local.bucket_arn}/*",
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
  bucket     = local.bucket_name
  policy     = data.aws_iam_policy_document.tls_only.json
  depends_on = [aws_s3_bucket_public_access_block.files]
}

resource "aws_s3_bucket_lifecycle_configuration" "files" {
  bucket     = local.bucket_name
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
