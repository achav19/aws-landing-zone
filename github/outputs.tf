output "aws_landing_zone_url" {
  description = "Web address of the landing zone repo."
  value       = module.aws_landing_zone.html_url
}

output "aws_landing_zone_clone_url" {
  description = "HTTPS address for git remote add."
  value       = module.aws_landing_zone.clone_url
}
