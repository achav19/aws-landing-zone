variable "github_owner" {
  description = "GitHub account that owns the repos."
  type        = string
  default     = "achav19"
}

variable "aws_region" {
  description = "AWS region that the workflows deploy to."
  type        = string
  default     = "us-east-1"
}
