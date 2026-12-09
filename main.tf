# ------------------------------------------------------------------
# DEMO ONLY: these resources are INTENTIONALLY INSECURE.
# They exist so the security pipeline has real problems to catch.
# This repo is scanned, never deployed. Do not run `terraform apply`.
# ------------------------------------------------------------------

provider "aws" {
  region = "us-east-1"
}

# PLANTED ISSUE 1: SSH (port 22) open to the entire internet.
resource "aws_security_group" "bad_sg" {
  name        = "bad-security-group"
  description = "Demo: allows SSH from anywhere"

  ingress {
    description = "SSH from anywhere (insecure on purpose)"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# PLANTED ISSUE 2: storage bucket with public access allowed.
resource "aws_s3_bucket" "public_bucket" {
  bucket = "demo-public-bucket-terraform-scanner"
}

resource "aws_s3_bucket_public_access_block" "public_bucket" {
  bucket                  = aws_s3_bucket.public_bucket.id
  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}
