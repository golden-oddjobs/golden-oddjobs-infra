variable "aws_region" {
  description = "AWS region."
  type        = string
}

variable "frontend_origins" {
  description = "Allowed frontend origins."
  type        = list(string)
}

variable "api_secret" {
  description = "Value of the x-api-secret header added to each HTTP integration."
  type        = string
  sensitive   = true
}

variable "apps_public_ip" {
  description = "Public IP of the apps host."
  type        = string
}

variable "kafka_public_ip" {
  description = "Public IP of the Kafka host."
  type        = string
}

variable "audit_function_name" {
  description = "Audit reader function name."
  type        = string
}

variable "audit_invoke_arn" {
  description = "Audit reader invoke ARN."
  type        = string
}

variable "log_retention_days" {
  description = "Log retention in days."
  type        = number
}

variable "demo_user_emails" {
  description = "Email of each demo user by role."
  type        = map(string)

  validation {
    condition     = alltrue([for r in ["admin", "solicitante", "desarrollador"] : contains(keys(var.demo_user_emails), r)])
    error_message = "Emails are required for admin, solicitante and desarrollador."
  }
}
