terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    # Bootstrap this bucket first. Supply values with a private backend config file.
    use_lockfile = true
  }
}

provider "aws" {
  region              = var.aws_region
  allowed_account_ids = [var.account_id]
}

data "aws_partition" "current" {}

variable "team_name" {
  type        = string
  description = "Administrator-assigned team name."

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.team_name))
    error_message = "Team name must contain lowercase letters, numbers or hyphens."
  }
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

variable "instance_type" {
  type        = string
  description = "Administrator-approved EC2 instance type."
  default     = "t3.medium"
}

variable "client_cidr" {
  type        = string
  description = "Approved CIDR allowed to access the website."

  validation {
    condition     = can(cidrnetmask(var.client_cidr))
    error_message = "client_cidr must be a valid CIDR, for example 203.0.113.10/32."
  }
}

variable "github_repo" {
  type        = string
  description = "GitHub owner/repository allowed to deploy from the protected main branch."
  default     = "ishwa11/Live_Defence_3_Team_4"

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repo))
    error_message = "github_repo must be in owner/repository format."
  }
}

variable "github_owner_id" {
  type        = string
  description = "Immutable numeric GitHub owner ID used in the OIDC subject."

  validation {
    condition     = can(regex("^[0-9]+$", var.github_owner_id))
    error_message = "github_owner_id must contain only digits."
  }
}

variable "github_repository_id" {
  type        = string
  description = "Immutable numeric GitHub repository ID used in the OIDC subject."

  validation {
    condition     = can(regex("^[0-9]+$", var.github_repository_id))
    error_message = "github_repository_id must contain only digits."
  }
}

variable "github_branch" {
  type        = string
  description = "Only this branch can assume the GitHub Actions deployment role."
  default     = "main"

  validation {
    condition     = var.github_branch == "main"
    error_message = "The GitHub deployment role is intentionally restricted to the main branch."
  }
}

variable "create_github_oidc" {
  type        = bool
  description = "Create the GitHub OIDC provider when no existing provider ARN is supplied."
  default     = true
}

variable "existing_github_oidc_provider_arn" {
  type        = string
  description = "Existing account-level GitHub OIDC provider ARN to reuse; leave empty to create it when create_github_oidc is true."
  default     = ""

  validation {
    condition     = var.existing_github_oidc_provider_arn == "" || var.existing_github_oidc_provider_arn == "arn:aws:iam::${var.account_id}:oidc-provider/token.actions.githubusercontent.com"
    error_message = "existing_github_oidc_provider_arn must be empty or the GitHub OIDC provider ARN in account_id."
  }
}

locals {
  github_oidc_url             = "https://token.actions.githubusercontent.com"
  default_github_oidc_arn     = "arn:${data.aws_partition.current.partition}:iam::${var.account_id}:oidc-provider/token.actions.githubusercontent.com"
  github_oidc_provider_arn    = var.existing_github_oidc_provider_arn != "" ? var.existing_github_oidc_provider_arn : local.default_github_oidc_arn
  create_github_oidc_provider = var.create_github_oidc && var.existing_github_oidc_provider_arn == ""
  github_repo_parts           = split("/", var.github_repo)
  github_subject              = "repo:${local.github_repo_parts[0]}@${var.github_owner_id}/${local.github_repo_parts[1]}@${var.github_repository_id}:ref:refs/heads/${var.github_branch}"
}


resource "aws_vpc" "service" {
  cidr_block           = "10.20.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "servicedesk-vpc" }
}

resource "aws_internet_gateway" "service" {
  vpc_id = aws_vpc.service.id
  tags   = { Name = "servicedesk-igw" }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.service.id
  cidr_block              = "10.20.1.0/24"
  map_public_ip_on_launch = true
  tags                    = { Name = "servicedesk-public-subnet" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.service.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.service.id
  }

  tags = { Name = "servicedesk-public-route" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "service" {
  name        = "servicedesk-web"
  description = "Approved ServiceDesk web access"
  vpc_id      = aws_vpc.service.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.client_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

data "aws_ami" "amazon_linux" {

  most_recent = true

  owners      = ["amazon"]
 
  filter {

    name   = "name"

    values = ["al2023-ami-2023.*-x86_64"]

  }
 
  filter {

    name   = "architecture"

    values = ["x86_64"]

  }
 
  filter {

    name   = "state"

    values = ["available"]

  }

}
 


# Reference existing administrator-managed IAM resources
data "aws_iam_instance_profile" "existing_ec2" {
  name = "c2c-${var.team_name}-ec2"
}
data "aws_iam_role" "existing_github" {
  name = "c2c-${var.team_name}-github"
}

resource "aws_instance" "service" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.service.id]
  associate_public_ip_address = true
  iam_instance_profile        = data.aws_iam_instance_profile.existing_ec2.name
  user_data                   = file("${path.module}/user-data.sh")

  root_block_device {
    volume_type           = "gp3"
    volume_size           = 20
    encrypted             = true
    delete_on_termination = true
  }

  tags = { Name = "servicedesk-pro-v1" }
}
