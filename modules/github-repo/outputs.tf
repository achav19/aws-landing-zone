output "html_url" {
  description = "Web address of the repo."
  value       = github_repository.this.html_url
}

output "clone_url" {
  description = "HTTPS address for git remote add."
  value       = github_repository.this.http_clone_url
}
