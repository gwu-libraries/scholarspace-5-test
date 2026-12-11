terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 4.16"
    }
  }

  backend "s3" {
    use_lockfile = true
  }

  # Temporarily restrict Terraform version due to HashiCorp vulnerability
  # Upper-bound should be removed when HashiCorp addresses security concerns
  # https://discuss.hashicorp.com/t/hcsec-2026-64-security-update-regarding-hashicorp-ci-systems-updated-december-8-2026/78844
  required_version = ">= 1.3.0, <= 1.17.3"
}

provider "aws" {
  region = var.aws_region
}
