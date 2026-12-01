# Retains the application bucket independently of repository binaries on EFS.
resource "aws_s3_bucket" "app_bucket" {
  bucket = var.s3_bucket_name

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name = "${var.site_prefix}_prod_app_bucket"
  }
}

# Explicitly disables S3 object versioning for the application bucket.
resource "aws_s3_bucket_versioning" "app_bucket_versioning" {
  bucket = aws_s3_bucket.app_bucket.id

  versioning_configuration {
    status = "Disabled"
  }
}

# Encrypts application objects at rest using S3-managed encryption keys.
resource "aws_s3_bucket_server_side_encryption_configuration" "app_bucket_encryption" {
  bucket = aws_s3_bucket.app_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Prevents public ACLs and policies from exposing application objects.
resource "aws_s3_bucket_public_access_block" "app_bucket_public_access" {
  bucket = aws_s3_bucket.app_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Stores temporary derivatives separately so cache expiry cannot reach preservation storage.
resource "aws_s3_bucket" "derivative_cache_bucket" {
  bucket = var.s3_derivative_cache_bucket_name

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name = "${var.site_prefix}_derivative_cache"
  }
}

# Encrypts cached derivatives at rest using S3-managed encryption keys.
resource "aws_s3_bucket_server_side_encryption_configuration" "derivative_cache_bucket_encryption" {
  bucket = aws_s3_bucket.derivative_cache_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Prevents public ACLs and policies from exposing temporary derivatives.
resource "aws_s3_bucket_public_access_block" "derivative_cache_bucket_public_access" {
  bucket = aws_s3_bucket.derivative_cache_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Only the derivative cache expires; completed derivatives live in repository storage on EFS.
resource "aws_s3_bucket_lifecycle_configuration" "derivative_cache_bucket_lifecycle" {
  bucket = aws_s3_bucket.derivative_cache_bucket.id

  rule {
    id     = "expire-derivative-cache"
    status = "Enabled"

    filter {}

    expiration {
      days = 7
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
