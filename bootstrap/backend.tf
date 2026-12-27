# Stores this stack's state in S3. The bucket and region come from backend.hcl,
# which Git ignores because the bucket name contains the AWS account ID:
#
#   terraform init -backend-config="backend.hcl"

terraform {
  backend "s3" {
    # Each stack needs its own key, or stacks would overwrite each other's state.
    key          = "bootstrap/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}
