terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  # Every resource below automatically gets these tags.
  default_tags {
    tags = {
      Project   = local.project_name_final
      ManagedBy = "Terraform"
    }
  }
}
