output "instance_ids" {
  description = "Instance IDs by host role."
  value       = { for k, i in aws_instance.this : k => i.id }
}

output "container_log_groups" {
  description = "Container log groups by host role."
  value       = { for k, g in aws_cloudwatch_log_group.containers : k => g.name }
}
