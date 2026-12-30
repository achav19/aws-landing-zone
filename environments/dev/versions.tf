terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = local.aws_region

  # The Environment tag also controls access: each deploy role is blocked from
  # changing resources tagged for another environment.
  default_tags {
    tags = {
      Project     = "aws-landing-zone"
      ManagedBy   = "terraform"
      Environment = local.environment
    }
  }
}
