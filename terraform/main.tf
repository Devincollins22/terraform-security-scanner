# INTENTIONALLY INSECURE - for learning only. Do not deploy.
# Each resource has one security mistake for the scanners to find.

provider "aws" {
  region = "us-east-1"
}

# Mistake 1: SSH (port 22) is open to the whole internet
resource "aws_security_group" "ssh" {
  name        = "demo-ssh"
  description = "Allow SSH"

  ingress {
    description = "SSH from anywhere"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Mistake 2: S3 bucket with public access allowed
resource "aws_s3_bucket" "files" {
  bucket = "demo-public-files-bucket"
}

resource "aws_s3_bucket_public_access_block" "files" {
  bucket                  = aws_s3_bucket.files.id
  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

# Mistake 3: Hard drive (EBS volume) is not encrypted
resource "aws_ebs_volume" "data" {
  availability_zone = "us-east-1a"
  size              = 10
  encrypted         = false
}

# Mistake 4: A secret API key written directly in the code (fake, randomly generated)
locals {
  api_key = "e8e4a08361a68bdb2089e973b6be5078"
}
