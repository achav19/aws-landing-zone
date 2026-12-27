variable "name" {
  description = "Repository name."
  type        = string
}

variable "description" {
  description = "Short description shown on GitHub."
  type        = string
}

variable "visibility" {
  description = "public or private. Environments and rules need a public repo on GitHub Free."
  type        = string
  default     = "public"

  validation {
    condition     = contains(["public", "private"], var.visibility)
    error_message = "Use public or private."
  }
}

variable "topics" {
  description = "Topics shown on GitHub."
  type        = list(string)
  default     = []
}

variable "protect_main" {
  description = "Require pull requests for main. Turn on after the first push, because an empty repo has no main branch yet."
  type        = bool
  default     = false
}

variable "environments" {
  description = "Deployment environments. When require_approval is true, a reviewer must approve each deployment."
  type = map(object({
    require_approval = bool
  }))
  default = {}
}

variable "reviewer_user_ids" {
  description = "Numeric GitHub user IDs that can approve deployments."
  type        = list(number)
  default     = []
}

variable "actions_variables" {
  description = "Repository variables for GitHub Actions. These are readable, so never put secrets here."
  type        = map(string)
  default     = {}
}

variable "allowed_actions" {
  description = "Third-party actions that workflows may use, besides those made by GitHub."
  type        = list(string)
  default     = []
}
