output "api_endpoint" {
  description = "API Gateway base URL."
  value       = module.identity_api.api_endpoint
}

output "cognito" {
  description = "Cognito settings used by the frontend."
  value = {
    user_pool_id = module.identity_api.user_pool_id
    client_id    = module.identity_api.client_id
    authority    = module.identity_api.issuer_url
    hosted_ui    = module.identity_api.hosted_ui_url
  }
}

output "ec2" {
  description = "Instance IDs and IP addresses."
  value = {
    apps_instance_id  = module.compute.instance_ids["apps"]
    kafka_instance_id = module.compute.instance_ids["kafka"]
    apps_public_ip    = module.network.apps_public_ip
    kafka_public_ip   = module.network.kafka_public_ip
    apps_private_ip   = local.apps_private_ip
    kafka_private_ip  = local.kafka_private_ip
  }
}

output "kafka_ui_url" {
  description = "Kafka UI URL, reachable from admin_cidr only."
  value       = "http://${module.network.kafka_public_ip}:8080"
}

output "kafka_ui_password" {
  description = "Kafka UI admin password."
  value       = random_password.kafka_ui.result
  sensitive   = true
}

output "demo_users" {
  description = "Demo user credentials by role."
  value       = module.identity_api.demo_users
  sensitive   = true
}

output "cloudwatch_dashboard_url" {
  description = "CloudWatch dashboard URL."
  value       = module.observability.dashboard_url
}

output "vercel_deployment_url" {
  description = "URL of the Vercel deployment."
  value       = try(module.frontend[0].deployment_url, null)
}
