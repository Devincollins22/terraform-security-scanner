# 5 secure resources and 5 insecure resources.
# Each insecure resource had ONE planted mistake. All 5 are now fixed (marked "FIXED").
# This file is for scanning practice only. Do not deploy it.

provider "aws" {
  region = "us-east-1"
}

# =====================  SECURE  =====================

# 1. Firewall: SSH only from the private office network
resource "aws_security_group" "good_ssh" {
  name        = "good-ssh"
  description = "SSH from office network only"
  ingress {
    description = "SSH from office"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"]
  }
}

# 2. Disk: encrypted
resource "aws_ebs_volume" "good_disk" {
  availability_zone = "us-east-1a"
  size              = 10
  encrypted         = true
}

# 3. Permissions: can only read files from one bucket
resource "aws_iam_policy" "good_policy" {
  name = "good-read-only"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:GetObject"]
      Resource = ["arn:aws:s3:::company-reports/*"]
    }]
  })
}

# 4. Password rules: long, complex passwords
resource "aws_iam_account_password_policy" "good_passwords" {
  minimum_password_length      = 14
  require_uppercase_characters = true
  require_lowercase_characters = true
  require_numbers              = true
  require_symbols              = true
  password_reuse_prevention    = 24
  max_password_age             = 90
}

# 5. Encryption key: rotated every year
resource "aws_kms_key" "good_key" {
  description         = "Good encryption key"
  enable_key_rotation = true
}

# =====================  INSECURE (now fixed)  =====================

# 1. Firewall: was SSH open to the whole internet
resource "aws_security_group" "bad_ssh" {
  name        = "bad-ssh"
  description = "SSH from office network only"
  ingress {
    description = "SSH from office"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"] # FIXED: was 0.0.0.0/0 (the whole internet)
  }
}

# 2. Disk: was not encrypted
resource "aws_ebs_volume" "bad_disk" {
  availability_zone = "us-east-1a"
  size              = 10
  encrypted         = true # FIXED: was false
}

# 3. Permissions: was full admin on everything
resource "aws_iam_policy" "bad_policy" {
  name = "bad-admin"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:GetObject"]                     # FIXED: was "*" (every action)
      Resource = ["arn:aws:s3:::company-reports/*"] # FIXED: was "*" (every resource)
    }]
  })
}

# 4. Password rules: passwords could be very short
resource "aws_iam_account_password_policy" "bad_passwords" {
  minimum_password_length      = 14 # FIXED: was 6
  require_uppercase_characters = true
  require_lowercase_characters = true
  require_numbers              = true
  require_symbols              = true
  password_reuse_prevention    = 24
  max_password_age             = 90
}

# 5. Encryption key: was never rotated
resource "aws_kms_key" "bad_key" {
  description         = "Bad encryption key"
  enable_key_rotation = true # FIXED: was false
}
