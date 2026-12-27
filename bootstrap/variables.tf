variable "aws_region" {
  description = "Region for the state bucket and the rest of the lab."
  type        = string
  default     = "us-east-1"
}

variable "project" {
  description = "Short name used in resource names and tags."
  type        = string
  default     = "aws-landing-zone"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,24}$", var.project))
    error_message = "Use 3-25 lowercase letters, numbers or hyphens, starting with a letter."
  }
}

variable "budget_alert_email" {
  description = "Address that receives budget alerts. Set it in terraform.tfvars, which Git ignores."
  type        = string

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.budget_alert_email))
    error_message = "Enter a valid email address."
  }
}

variable "monthly_budget_usd" {
  description = "Monthly usage, in USD, that the alerts are measured against."
  type        = number
  default     = 5

  validation {
    condition     = var.monthly_budget_usd > 0
    error_message = "The budget must be more than 0."
  }
}

variable "github_subject_prefix" {
  description = "Identity that GitHub sends for this repo, including its permanent IDs. Get it from: gh api repos/OWNER/REPO/actions/oidc/customization/sub"
  type        = string
  default     = "repo:achav19@374328615/aws-landing-zone@1513987003"

  validation {
    condition     = can(regex("^repo:[^*:/]+@[0-9]+/[^*:/]+@[0-9]+$", var.github_subject_prefix))
    error_message = "Use the form repo:OWNER@ID/REPO@ID, without wildcards."
  }
}

variable "environments" {
  description = "Environments that get their own deploy role. Names must match the GitHub environments."
  type        = set(string)
  default     = ["dev", "staging", "prod"]
}
