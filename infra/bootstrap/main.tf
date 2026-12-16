terraform {
  required_version = ">= 1.10.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region              = var.aws_region
  allowed_account_ids = [var.account_id]
}

variable "aws_region" {
  type        = string
  description = "Approved AWS region."
  default     = "ap-south-1"
}

variable "account_id" {
  type        = string
  description = "Expected 12-digit AWS account ID."

  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "account_id must contain exactly 12 digits."
  }
}

variable "bucket_prefix" {
  type        = string
  description = "Globally unique lowercase suffix used in bucket names."

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,28}[a-z0-9]$", var.bucket_prefix))
    error_message = "bucket_prefix must be 3-30 lowercase letters, numbers, or internal hyphens, and start/end with a letter or number."
  }
}

resource "aws_s3_bucket" "terraform_state" {
  bucket = "servicedesk-tfstate-${var.bucket_prefix}"

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name    = "servicedesk-terraform-state"
    Project = "ServiceDeskPro"
    Purpose = "terraform-state"
  }
}

resource "aws_s3_bucket_versioning" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "terraform_state" {
  bucket                  = aws_s3_bucket.terraform_state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
