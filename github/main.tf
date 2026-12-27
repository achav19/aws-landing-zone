# To create another repo, copy the module block, then change its label and values.

data "github_user" "owner" {
  username = var.github_owner
}

module "aws_landing_zone" {
  source = "../modules/github-repo"

  name        = "aws-landing-zone"
  description = "Single-account AWS landing zone lab built with Terraform"
  visibility  = "public"
  topics      = ["aws", "terraform", "landing-zone", "networking"]

  # Change to true after the first push to main.
  protect_main = false

  environments = {
    dev     = { require_approval = false }
    staging = { require_approval = false }
    prod    = { require_approval = true }
  }

  reviewer_user_ids = [tonumber(data.github_user.owner.id)]

  actions_variables = {
    AWS_REGION = var.aws_region
  }

  allowed_actions = [
    "aws-actions/configure-aws-credentials@*",
    "hashicorp/setup-terraform@*",
  ]
}
