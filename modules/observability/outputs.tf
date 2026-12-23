output "alarm_topic_arn" {
  description = "ARN of the alarms topic."
  value       = aws_sns_topic.alarms.arn
}

output "dashboard_url" {
  description = "Dashboard console URL."
  value       = "https://${var.aws_region}.console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards/dashboard/${aws_cloudwatch_dashboard.main.dashboard_name}"
}
