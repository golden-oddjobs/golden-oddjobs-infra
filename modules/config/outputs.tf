output "env_param_names" {
  description = "SSM parameter name of each host's .env file."
  value = {
    apps  = "/golden-oddjobs/apps/dotenv"
    kafka = "/golden-oddjobs/kafka/dotenv"
  }
}

output "pat_param_name" {
  description = "SSM parameter name of the GitHub PAT."
  value       = "/golden-oddjobs/ci/github-runner-pat"
}

output "env_contents" {
  description = "Rendered .env file of each host."
  value       = local.env_contents
  sensitive   = true
}
