# SECURE version of the same five resources.
# Every planted issue from ../insecure is fixed. A few best-practice checks that are
# out of scope for this demo are skipped inline with a written reason, which is how
# exceptions are handled in a real pipeline (reviewable in the PR, not hidden).

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

variable "admin_cidr" {
  description = "Trusted network allowed to SSH (for example a VPN range)"
  type        = string
  default     = "10.0.0.0/24"
}

# Customer-managed KMS key used to encrypt S3, RDS and EBS
resource "aws_kms_key" "main" {
  description         = "Demo data encryption key"
  enable_key_rotation = true
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AccountAdmin"
      Effect    = "Allow"
      Principal = { AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root" }
      Action    = "kms:*"
      Resource  = "*"
    }]
  })
}

data "aws_caller_identity" "current" {}

# 1. Security group: SSH only from a trusted range
resource "aws_security_group" "ssh" {
  #checkov:skip=CKV2_AWS_5:Demo has no EC2 instance to attach the group to
  name        = "demo-ssh"
  description = "SSH access from trusted network only"

  ingress {
    description = "SSH from admin network"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr] # FIXED: private range only
  }
}

# 2. S3 bucket: public access fully blocked, encrypted, versioned, logged
resource "aws_s3_bucket" "data" {
  #checkov:skip=CKV_AWS_144:Cross-region replication is out of scope for this demo
  #checkov:skip=CKV2_AWS_62:Event notifications are out of scope for this demo
  #checkov:skip=CKV2_AWS_61:Lifecycle rules are out of scope for this demo
  bucket = "demo-secure-data-bucket"
}

resource "aws_s3_bucket_public_access_block" "data" {
  bucket                  = aws_s3_bucket.data.id
  block_public_acls       = true # FIXED
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "data" {
  bucket = aws_s3_bucket.data.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.main.arn
    }
  }
}

resource "aws_s3_bucket_versioning" "data" {
  bucket = aws_s3_bucket.data.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "data" {
  bucket        = aws_s3_bucket.data.id
  target_bucket = "demo-central-access-logs"
  target_prefix = "data/"
}

# 3. RDS database: private, encrypted, password managed by AWS Secrets Manager
resource "aws_db_instance" "app" {
  #checkov:skip=CKV_AWS_157:Multi-AZ is a cost/availability choice, not a security fix
  #checkov:skip=CKV_AWS_118:Enhanced monitoring is out of scope for this demo
  identifier                          = "demo-db"
  engine                              = "mysql"
  instance_class                      = "db.t3.micro"
  allocated_storage                   = 20
  username                            = "admin"
  manage_master_user_password         = true # FIXED: no password in code
  publicly_accessible                 = false # FIXED
  storage_encrypted                   = true  # FIXED
  kms_key_id                          = aws_kms_key.main.arn
  iam_database_authentication_enabled = true
  deletion_protection                 = true
  backup_retention_period             = 7
  auto_minor_version_upgrade          = true
  copy_tags_to_snapshot               = true
  enabled_cloudwatch_logs_exports     = ["audit", "error", "general", "slowquery"]
  performance_insights_enabled        = true
  performance_insights_kms_key_id     = aws_kms_key.main.arn
  skip_final_snapshot                 = false
  final_snapshot_identifier           = "demo-db-final"
}

# 4. EBS volume: encrypted with the customer-managed key
resource "aws_ebs_volume" "logs" {
  availability_zone = "us-east-1a"
  size              = 10
  encrypted         = true # FIXED
  kms_key_id        = aws_kms_key.main.arn
}

# 5. IAM policy: least privilege, read-only on one bucket
# tfsec:ignore:aws-iam-no-policy-wildcards The /* only covers objects inside this one bucket, which GetObject requires
resource "aws_iam_policy" "app" {
  name = "demo-app-policy"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:GetObject", "s3:ListBucket"] # FIXED: only what the app needs
      Resource = [aws_s3_bucket.data.arn, "${aws_s3_bucket.data.arn}/*"]
    }]
  })
}
