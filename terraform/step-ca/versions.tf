terraform {
  # Write-only arguments (secret_string_wo) need 1.11.
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }

  # Configured per environment: terraform init -backend-config=<environment>.s3.tfbackend
  backend "s3" {}
}

# No arguments: the region, the credentials and, locally, Floci's endpoint and CA come from the
# environment (AWS_REGION, AWS_ENDPOINT_URL, AWS_CA_BUNDLE...), as for the AWS CLI.
provider "aws" {
  default_tags {
    tags = var.tags
  }
}
