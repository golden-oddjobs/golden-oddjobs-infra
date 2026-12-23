variable "aws_region" {
  description = "AWS region."
  type        = string
}

variable "alarm_email" {
  description = "Email subscribed to the alarms."
  type        = string
  default     = ""
}

variable "instance_ids" {
  description = "Instance IDs by host role."
  type        = map(string)
}

variable "function_names" {
  description = "Function names by source directory."
  type        = map(string)
}

variable "dlq_names" {
  description = "Dead-letter queue names."
  type        = list(string)
}

variable "report_queues" {
  description = "Report queue names."
  type        = list(string)
}

variable "api_id" {
  description = "HTTP API ID."
  type        = string
}

variable "container_logs" {
  description = "Container log groups by host role."
  type        = map(string)
}
