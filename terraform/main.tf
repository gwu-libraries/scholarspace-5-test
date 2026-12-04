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

  required_version = ">= 1.3.0"
}

provider "aws" {
  region = var.aws_region
}
