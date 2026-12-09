terraform {
  # 1.10+ is required for S3 native state locking (use_lockfile)
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Remote state in S3. The bucket name and region are NOT hard-coded here:
  # the GitHub Actions workflow passes them with -backend-config at `terraform init`,
  # using the TF_STATE_BUCKET secret and the AWS_REGION value from the workflow.
  backend "s3" {
    key          = "lab147/terraform.tfstate"
    use_lockfile = true
    encrypt      = true
  }
}

provider "aws" {
  region = var.aws_region

  # These tags are added to every resource Terraform creates
  default_tags {
    tags = {
      Project   = "lab147-terraform-github-actions"
      Student   = var.student_name
      ManagedBy = "terraform-github-actions"
    }
  }
}
