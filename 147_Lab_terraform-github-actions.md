# Lab 147: Managing AWS Infrastructure with Terraform and GitHub Actions

## Goal

In this lab you set up a **CI/CD pipeline for infrastructure**. Your Terraform code lives in a GitHub repository. Each time you push a change to the `main` branch, GitHub Actions runs Terraform and updates your AWS account to match the code.

When you finish, you will be able to:

- Explain how GitHub Actions runs Terraform automatically (Infrastructure as Code + CI/CD)
- Store cloud credentials safely with **GitHub Secrets**
- Explain why Terraform needs **remote state** (an S3 bucket) when it runs in a pipeline
- Create, update and destroy AWS resources by pushing code, without running Terraform on your computer

## What you will build

```
 You                     GitHub                                AWS account
 ───                     ──────                                ───────────
 edit terraform.tfvars
 git push  ───────────►  main branch
                         │
                         ▼
                         GitHub Actions workflow
                         (terraform init / plan / apply)
                         │   uses secrets:
                         │   AWS_ACCESS_KEY_ID
                         │   AWS_SECRET_ACCESS_KEY
                         │   TF_STATE_BUCKET
                         │
                         ├─────────────────────────────────►  S3 bucket (Terraform state)
                         │
                         └─────────────────────────────────►  Default VPC
                                                              ├─ Security group (HTTP port 80)
                                                              └─ EC2 Linux VM running a web page
```

The VM runs Amazon Linux 2023 and Apache, and serves a web page with your name on it.

## Prerequisites

- A GitHub account
- An AWS account where you can create IAM users, S3 buckets and EC2 instances
- A web browser. Installing Git or Terraform on your computer is **optional**: you can do the whole lab in the GitHub website.

> **Cost warning:** The EC2 instance (`t3.micro`) costs a few cents per hour, or nothing if your account has Free Tier or credits. **Always finish with Step 10 (Destroy)** so nothing keeps running.

---

## Step 1: Fork the repository

1. Open the lab repository: https://github.com/omar-dengo/terraform-with-github-actions
2. Click **Fork** (top right) → **Create fork**. You now have your own copy at `https://github.com/<your-user>/terraform-with-github-actions`.
3. In **your fork**, open the **Actions** tab. GitHub disables workflows on forks by default. Click **"I understand my workflows, go ahead and enable them"**.

> From now on, work only in **your fork**, never in the instructor's repository.

## Step 2: Explore the repository

Look around the files before changing anything:

| File                                      | What it does                                                                                             |
| ----------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| `terraform/versions.tf`                   | Terraform and AWS provider versions, plus the **S3 backend** where state is stored                       |
| `terraform/variables.tf`                  | Input variables: `student_name`, `page_message`, `instance_type`, `aws_region`                           |
| `terraform/main.tf`                       | Finds the default VPC and the latest Amazon Linux AMI, then creates a security group and an EC2 instance |
| `terraform/user_data.sh.tftpl`            | Script the VM runs on first boot: installs Apache and writes the web page                                |
| `terraform/outputs.tf`                    | Values printed after apply: instance ID, public IP and website URL                                       |
| `terraform/terraform.tfvars`              | **The values you will edit**                                                                             |
| `.github/workflows/terraform.yml`         | Pipeline that runs **plan + apply** on every push to `main`                                              |
| `.github/workflows/terraform-destroy.yml` | Pipeline you start by hand to **destroy** everything                                                     |

**Question:** Open `.github/workflows/terraform.yml`. Which event starts the workflow? Which folders must change for it to run?

## Step 3: Create an S3 bucket for Terraform state

Terraform keeps a **state file** that records what it has created. A GitHub Actions runner is a temporary machine that is deleted after every run. If the state were stored on the runner, Terraform would forget your VM after each run and create a new one every time. So the state goes in S3.

1. Sign in to the **AWS Console** and check that the region (top right) is **N. Virginia (us-east-1)**.
2. Go to **S3** → **Create bucket**.
3. **Bucket name:** it must be unique across all of AWS, for example `tfstate-lab147-<yourname>-<random-number>`. Write it down.
4. Leave **Block all public access** turned on.
5. Under **Bucket Versioning**, choose **Enable**. This keeps old versions of your state in case of mistakes.
6. Click **Create bucket**.

> Using another region? Create the bucket there, and in Step 5 also add a repository **variable** (not a secret) named `AWS_REGION` with that region code, for example `us-west-2`.

## Step 4: Create an IAM user for GitHub Actions

GitHub needs AWS credentials to create resources. Create a dedicated user for the pipeline instead of using your own login.

1. Go to **IAM** → **Users** → **Create user**.
2. **User name:** `github-actions-lab147`. Do **not** give it console access. Click **Next**.
3. Choose **Attach policies directly**, select **`AmazonEC2FullAccess`**, then click **Next** → **Create user**.
4. Open the new user → **Permissions** tab → **Add permissions** → **Create inline policy** → **JSON**. Paste the policy below and replace `YOUR-BUCKET-NAME` (two places) with the bucket name from Step 3:

   ```json
   {
     "Version": "2012-10-17",
     "Statement": [
       {
         "Sid": "ListStateBucket",
         "Effect": "Allow",
         "Action": "s3:ListBucket",
         "Resource": "arn:aws:s3:::YOUR-BUCKET-NAME"
       },
       {
         "Sid": "ReadWriteStateFiles",
         "Effect": "Allow",
         "Action": ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"],
         "Resource": "arn:aws:s3:::YOUR-BUCKET-NAME/*"
       }
     ]
   }
   ```

   Name the policy `terraform-state-lab147` and click **Create policy**.

   > This is the **principle of least privilege**: the pipeline can use only *your state bucket*, not every bucket in the account.

5. Open the **Security credentials** tab → **Create access key** → choose **Third-party service** (or **Other**) → **Create access key**.
6. Copy the **Access key ID** and the **Secret access key**. You can see the secret only once.

> **Never** put these keys in a file in your repository. A public repo with AWS keys in it gets abused within minutes.

## Step 5: Add the GitHub Secrets

In **your fork**: **Settings** → **Secrets and variables** → **Actions** → **New repository secret**. Create these three secrets:

| Name                    | Value                                                   |
| ----------------------- | ------------------------------------------------------- |
| `AWS_ACCESS_KEY_ID`     | The access key ID from Step 4                           |
| `AWS_SECRET_ACCESS_KEY` | The secret access key from Step 4                       |
| `TF_STATE_BUCKET`       | The bucket name from Step 3 (only the name, no `s3://`) |

Secrets are encrypted. After you save one, nobody can read it again, not even you, and GitHub hides its value in workflow logs (`***`).

**Question:** Find where the workflow uses each secret. Look for `${{ secrets.... }}` in `.github/workflows/terraform.yml`.

## Step 6: Personalize the project and push to `main`

1. In your fork, open `terraform/terraform.tfvars` and click the **pencil icon** (Edit).
2. Change `student_name` to your name: lowercase letters, numbers and hyphens only, for example `jdoe`.

   ```hcl
   student_name = "jdoe"
   page_message = "Hello from Terraform + GitHub Actions!"
   ```

3. Click **Commit changes** → choose **Commit directly to the `main` branch** → **Commit changes**.

<details>
<summary>Prefer Git on your computer? Click here.</summary>

```bash
git clone https://github.com/<your-user>/terraform-with-github-actions.git
cd terraform-with-github-actions
# edit terraform/terraform.tfvars
git add terraform/terraform.tfvars
git commit -m "Set my student name"
git push origin main
```
</details>

This push is the trigger. You do not run any Terraform command yourself.

## Step 7: Watch the pipeline deploy

1. Open the **Actions** tab. A run named **Terraform Apply** has started.
2. Click it, then click the **Plan and apply** job, and open each step to read its log:

| Step                      | What happens                                                        |
| ------------------------- | ------------------------------------------------------------------- |
| Check lab setup           | Confirms that the secrets exist and that you changed `student_name` |
| Configure AWS credentials | Loads the secrets as AWS credentials on the runner                  |
| Set up Terraform          | Installs Terraform on the temporary runner                          |
| Terraform format check    | `terraform fmt -check`: fails if code is not formatted correctly    |
| Terraform init            | Downloads the AWS provider and connects to the **S3 backend**       |
| Terraform validate        | Checks the syntax and the configuration                             |
| Terraform plan            | Shows what will be created, changed or destroyed                    |
| Terraform apply           | Makes the changes in AWS                                            |
| Show outputs              | Prints the public IP and the website URL                            |

3. In the **plan** log, find the line `Plan: 2 to add, 0 to change, 0 to destroy.` Which 2 resources are they?
4. When the run is green ✅, scroll to the **summary** at the bottom of the run page to find your **Website** URL.

## Step 8: Verify in AWS

1. Open the **Website** URL (`http://<public-ip>`). Wait 1-2 minutes if it does not load yet, because the VM is still installing Apache. You should see your name.
   > Use `http://`, not `https://`. The VM only serves HTTP.

- **SEND SS SHOWING THE PAGE**

2. **EC2 console** → **Instances**: find `<your-name>-lab147-web`. Open its **Tags** tab. The tags `ManagedBy`, `Project` and `Student` were added automatically by `default_tags` in `versions.tf`.
3. **S3 console** → your bucket → `lab147/terraform.tfstate`. This is the state file the pipeline wrote. Download it and open it: it is JSON describing your resources.

## Step 9: Change the infrastructure through Git

This is the main idea of the lab: **the repository is the source of truth**. To change the cloud, you change the code.

### 9a. An in-place update

1. Edit `terraform/main.tf`. In the `aws_instance` `"web"` resource, add a tag:

   ```hcl
     tags = {
       Name        = "${var.student_name}-lab147-web"
       Environment = "lab"
     }
   ```

   > ⚠️ Notice the extra spaces after `Name`: Terraform's style aligns all the `=` signs in a block. If they are not aligned (or you used tabs), the **Terraform format check** step fails. The log shows a diff of what it expected. Fix the spacing, or run `terraform fmt -recursive` locally, and commit again.

2. Commit to `main`. In the new run, the plan says `~ update in-place` and `0 to add, 1 to change, 0 to destroy`.
3. Refresh the instance's **Tags** tab in the EC2 console: the new tag is there, and the **instance ID did not change**.

### 9b. A replacement

1. Edit `terraform/terraform.tfvars` and change `page_message`, for example `"My second deployment!"`. Commit to `main`.
2. In the plan you see `-/+ must be replaced`. The web page is created by `user_data`, which only runs on first boot, so Terraform builds a new VM (`user_data_replace_on_change = true`).
3. Open the **new** Website URL from the run summary. The public IP changed, and so did the message.

**Question:** What is the difference between `~` and `-/+` in a Terraform plan? Why does the difference matter for a production server?

### 9c. A failing pipeline

1. Edit `terraform/main.tf` and break the formatting, for example by removing the spaces before `=` in `instance_type = var.instance_type` so it reads `instance_type=var.instance_type`. Commit to `main`.
2. The run fails at **Terraform format check** ❌, and nothing in AWS was changed. Pipelines block bad code *before* it reaches the cloud.
3. Put the spaces back and commit again. The run turns green.

## Step 10: Destroy everything ⚠️

1. **Actions** tab → **Terraform Destroy** (left menu) → **Run workflow**.
2. Type `destroy` in the box and click **Run workflow**.
3. Wait for a green run. In the log: `Destroy complete! Resources: 2 destroyed.`
4. Check in the EC2 console that the instance is **Terminated**.

### Final cleanup (optional, if you don't plan to reuse the lab)

- **IAM** → user `github-actions-lab147` → **Security credentials** → deactivate and **delete the access key**, then delete the user.
- **S3** → empty and delete your state bucket. Because versioning is on, turn on **Show versions** to empty it completely.
- **GitHub** → Settings → Secrets → delete the three secrets.

> Watch out: a new push to `terraform/` on `main` after destroying will **create the resources again**.

---

## Troubleshooting

| Error                                                                                      | Cause / fix                                                                                                                                                              |
| ------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Actions tab shows no workflows or no runs                                                  | Workflows are disabled on forks: enable them (Step 1.3). Also, only changes in `terraform/` or the workflow file start a run. Use **Run workflow** to start one by hand. |
| `Repository secret ... is not set`                                                         | The secret is missing or misspelled. Names must match exactly (Step 5).                                                                                                  |
| `Edit terraform/terraform.tfvars and set student_name`                                     | You did not change `change-me` (Step 6).                                                                                                                                 |
| `student_name must be 3-20 characters...`                                                  | Use only lowercase letters, numbers and hyphens.                                                                                                                         |
| `InvalidClientTokenId` / `SignatureDoesNotMatch`                                           | The access keys are wrong. Create a new key and update both secrets. Check for extra spaces.                                                                             |
| `AccessDenied` on S3 / `Error refreshing state`                                            | The bucket name in `TF_STATE_BUCKET` does not match the inline policy, or the policy is missing (Step 4.4).                                                              |
| `NoSuchBucket` or wrong region                                                             | The bucket is in a different region. Set the repository variable `AWS_REGION` (Step 3 note).                                                                             |
| `Terraform format check` fails                                                             | Run `terraform fmt -recursive` locally, or fix the spacing/indentation by hand.                                                                                          |
| `UnauthorizedOperation` on EC2                                                             | The `AmazonEC2FullAccess` policy is not attached to the IAM user.                                                                                                        |
| `InvalidParameterCombination ... not eligible for Free Tier` / instance type not supported | Set `instance_type = "t2.micro"` in `terraform.tfvars`.                                                                                                                  |
| Website does not load                                                                      | Wait 2 minutes, and use `http://`, not `https://`.                                                                                                                       |
| `Error acquiring the state lock`                                                           | Another run is using the state. Wait for it to finish.                                                                                                                   |

## Review questions

1. Why can't the Terraform state stay on the GitHub Actions runner?
2. Why use GitHub Secrets instead of writing the keys in `versions.tf` or `terraform.tfvars`?
3. What would happen if two people pushed at the same time? Which two settings in this repo protect against that? *(Hint: look at `concurrency` in the workflow and `use_lockfile` in `versions.tf`.)*
4. The pipeline applies automatically on every push to `main`. In a real team, what would you add before `apply` to review changes first? *(Hint: pull requests, `terraform plan` as a PR check, required approvals, GitHub Environments.)*
5. Long-lived access keys are a risk. Research **GitHub OIDC with AWS**: how does it remove the need to store keys in secrets?
