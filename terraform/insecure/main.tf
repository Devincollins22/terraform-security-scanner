# INTENTIONALLY INSECURE - for scanner demo only. Do not deploy.
# Each resource has one planted misconfiguration that tfsec and Checkov should catch.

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

# 1. Security group: SSH open to the entire internet
resource "aws_security_group" "ssh" {
  name        = "demo-ssh"
  description = "SSH access"

  ingress {
    description = "SSH from anywhere"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"] # PLANTED: public SSH
  }
}

# 2. S3 bucket: public access block turned off
resource "aws_s3_bucket" "data" {
  bucket = "demo-insecure-data-bucket"
}

resource "aws_s3_bucket_public_access_block" "data" {
  bucket                  = aws_s3_bucket.data.id
  block_public_acls       = false # PLANTED: bucket can be made public
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

# 3. RDS database: reachable from the internet and not encrypted
resource "aws_db_instance" "app" {
  identifier          = "demo-db"
  engine              = "mysql"
  instance_class      = "db.t3.micro"
  allocated_storage   = 20
  username            = "admin"
  password            = "SuperSecret123!" # PLANTED: hardcoded password (low entropy, so no scanner flags it; see README)
  publicly_accessible = true              # PLANTED: public database
  storage_encrypted   = false             # PLANTED: no encryption at rest
  skip_final_snapshot = true
}

# 4. EBS volume: not encrypted
resource "aws_ebs_volume" "logs" {
  availability_zone = "us-east-1a"
  size              = 10
  encrypted         = false # PLANTED: no encryption at rest
}

# 5. IAM policy: full admin on everything
resource "aws_iam_policy" "app" {
  name = "demo-app-policy"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "*" # PLANTED: wildcard actions
      Resource = "*" # PLANTED: wildcard resources
    }]
  })
}

# 6. Hardcoded API key (fake, randomly generated for this demo)
locals {
  monitoring_api_key = "6a2fdfc4aada9b2e193606e24082d0aa" # PLANTED: secret committed to git
}
