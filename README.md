# terraform-with-github-actions

Lab repository: deploy and manage AWS infrastructure with **Terraform** driven by **GitHub Actions**.
Each push to `main` runs `terraform plan` + `apply` against the AWS account configured in the repository secrets.

**Lab instructions:** [147_Lab_terraform-github-actions.md](147_Lab_terraform-github-actions.md)

## Contents

- `terraform/`: an Amazon Linux EC2 web server in the default VPC, with state in S3
- `.github/workflows/terraform.yml`: plan + apply on push to `main`
- `.github/workflows/terraform-destroy.yml`: manual destroy (type `destroy` to confirm)

## Required repository secrets

| Secret | Purpose |
|---|---|
| `AWS_ACCESS_KEY_ID` | IAM user access key |
| `AWS_SECRET_ACCESS_KEY` | IAM user secret key |
| `TF_STATE_BUCKET` | S3 bucket name for Terraform state |

Optional repository **variable** `AWS_REGION` (default `us-east-1`).
