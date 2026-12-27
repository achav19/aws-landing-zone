# A GitHub repo with the same safe settings every time.

resource "github_repository" "this" {
  name        = var.name
  description = var.description
  visibility  = var.visibility
  topics      = var.topics

  has_issues   = true
  has_projects = false
  has_wiki     = false

  # One commit per pull request keeps the history of main easy to read.
  allow_squash_merge     = true
  allow_merge_commit     = false
  allow_rebase_merge     = false
  delete_branch_on_merge = true

  # If the repo is ever removed from this code, archive it instead of deleting it.
  archive_on_destroy = true

  lifecycle {
    prevent_destroy = true
  }
}

# Rules for main. They apply to everyone, including the owner.
resource "github_repository_ruleset" "main" {
  count = var.protect_main ? 1 : 0

  name        = "protect-main"
  repository  = github_repository.this.name
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["~DEFAULT_BRANCH"]
      exclude = []
    }
  }

  rules {
    deletion                = true
    non_fast_forward        = true
    required_linear_history = true

    pull_request {
      # GitHub doesn't let you approve your own pull request, so requiring an
      # approval would lock out a solo developer.
      required_approving_review_count   = 0
      required_review_thread_resolution = true
    }
  }
}

resource "github_repository_environment" "this" {
  for_each = var.environments

  repository  = github_repository.this.name
  environment = each.key

  # Approval steps can't be skipped, even by the repo owner.
  can_admins_bypass   = !each.value.require_approval
  prevent_self_review = false

  dynamic "reviewers" {
    for_each = each.value.require_approval ? [1] : []

    content {
      users = var.reviewer_user_ids
    }
  }

  deployment_branch_policy {
    protected_branches     = false
    custom_branch_policies = true
  }

  lifecycle {
    precondition {
      condition     = !each.value.require_approval || length(var.reviewer_user_ids) > 0
      error_message = "Set reviewer_user_ids when an environment requires approval."
    }
  }
}

# Only code that has been merged to main can deploy.
resource "github_repository_environment_deployment_policy" "main_only" {
  for_each = var.environments

  repository     = github_repository.this.name
  environment    = github_repository_environment.this[each.key].environment
  branch_pattern = "main"
}

# Workflows may only use actions from GitHub and the approved list.
resource "github_actions_repository_permissions" "this" {
  repository      = github_repository.this.name
  allowed_actions = "selected"

  allowed_actions_config {
    github_owned_allowed = true
    verified_allowed     = false
    patterns_allowed     = var.allowed_actions
  }
}

resource "github_actions_variable" "this" {
  for_each = var.actions_variables

  repository    = github_repository.this.name
  variable_name = each.key
  value         = each.value
}
