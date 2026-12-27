output "state_bucket_name" {
  description = "Use this as the bucket value in backend.hcl."
  value       = aws_s3_bucket.state.bucket
}

output "aws_region" {
  description = "Use this as the region value in backend.hcl."
  value       = var.aws_region
}
