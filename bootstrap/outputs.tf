output "state_bucket_name" {
  description = "Use this as the bucket value in backend.hcl."
  value       = aws_s3_bucket.state.bucket
}

output "aws_region" {
  description = "Use this as the region value in backend.hcl."
  value       = var.aws_region
}

output "github_plan_role_arn" {
  description = "Role for pull request plans."
  value       = aws_iam_role.plan.arn
}

output "github_deploy_role_arns" {
  description = "Deploy role for each environment."
  value       = { for env, role in aws_iam_role.deploy : env => role.arn }
}
