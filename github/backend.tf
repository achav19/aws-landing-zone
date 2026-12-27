# Same bucket as bootstrap, with a different key:
#
#   terraform init -backend-config="backend.hcl"

terraform {
  backend "s3" {
    key          = "github/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}
