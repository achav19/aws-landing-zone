# AWS landing zone lab

A single-account AWS landing zone built with Terraform, designed to cost as
little as possible.

| Folder | Purpose | Status |
|---|---|---|
| `bootstrap/` | S3 state bucket, budget alerts, GitHub sign-in roles | Deployed |
| `github/` | This repo's settings and environments, as code | Deployed |
| `modules/github-repo/` | Reusable template for new repos | In use |
| `modules/network/` | VPC, subnets, routing, gateway endpoints | Planned |
| `environments/` | dev, staging and prod, each with its own state | Planned |
| `.github/workflows/` | Plan on pull request, then dev, staging and prod (with approval) | Planned |

`bootstrap/` and `github/` are run from a PC. The environments will be deployed
by GitHub Actions.

## Run the bootstrap

Run these commands in PowerShell from the `bootstrap` folder.

Sign in, and check that the ARN ends in `user/terraform-admin`:

```powershell
aws login
aws sts get-caller-identity
```

Keep Terraform's large provider downloads out of OneDrive. Set this in every
new terminal, with a different last folder name for each stack:

```powershell
$env:TF_DATA_DIR = "$env:LOCALAPPDATA\terraform-data\bootstrap"
```

Create your settings file, then edit the email address in it:

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars
```

Connect to the state bucket. Copy `backend.hcl.example` to `backend.hcl`, put in
the bucket name, then run:

```powershell
terraform init -backend-config="backend.hcl"
```

Preview the changes, and apply them only after reading the plan:

```powershell
terraform plan -out tfplan
terraform apply tfplan
```

### First run in a new AWS account

The state bucket doesn't exist yet, so the first apply has to use local state:

1. Rename `backend.tf` to `backend.tf.off`.
2. Run `terraform init`, then the plan and apply commands above.
3. Rename the file back to `backend.tf` and create `backend.hcl`.
4. Run `terraform init -migrate-state -backend-config="backend.hcl"` and answer
   `yes` to copy the local state into the bucket.
