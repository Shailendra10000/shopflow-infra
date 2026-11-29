# --- Which Terraform and which AWS plugin to use ---
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }

  # --- Where Terraform keeps its state: the S3 bucket we just made ---
  backend "s3" {
    bucket       = "shopflow-tfstate-944870884752"
    key          = "shopflow/terraform.tfstate"   # the file's path inside the bucket
    region       = "us-east-2"
    encrypt      = true
    use_lockfile = true                           # stops two people applying at the same time
  }
}

# --- Talk to AWS in Ohio ---
provider "aws" {
  region = "us-east-2"
}