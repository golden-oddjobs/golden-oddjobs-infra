output "operation_log_table_name" {
  description = "Audit log table name."
  value       = aws_dynamodb_table.operation_log.name
}

output "operation_log_actor_index" {
  description = "Audit log index by actor."
  value       = "actor-index"
}

output "profile_table_name" {
  description = "Profile table name."
  value       = aws_dynamodb_table.profile.name
}
