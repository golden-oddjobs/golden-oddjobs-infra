output "report_topic_arn" {
  description = "ARN of the report topic."
  value       = aws_sns_topic.report.arn
}

output "function_names" {
  description = "Function names by source directory."
  value       = { for k, f in aws_lambda_function.this : k => f.function_name }
}

output "function_invoke_arns" {
  description = "Function invoke ARNs by source directory."
  value       = { for k, f in aws_lambda_function.this : k => f.invoke_arn }
}

output "queue_names" {
  description = "Report queue names."
  value       = [for q in aws_sqs_queue.report : q.name]
}

output "dlq_names" {
  description = "Dead-letter queue names."
  value       = [for q in aws_sqs_queue.dlq : q.name]
}
