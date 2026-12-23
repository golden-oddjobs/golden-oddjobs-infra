variable "lambda_role_arn" {
  description = "Execution role ARN."
  type        = string
}

variable "lambdas_source_dir" {
  description = "Absolute path to the Lambda sources."
  type        = string
}

variable "log_retention_days" {
  description = "Log retention in days."
  type        = number
}

variable "operation_log_table" {
  description = "Audit log table name."
  type        = string
}

variable "operation_log_index" {
  description = "Audit log index by actor."
  type        = string
}

variable "supabase_url" {
  description = "Supabase project URL."
  type        = string
}

variable "supabase_service_key" {
  description = "Supabase service_role key."
  type        = string
  sensitive   = true
}

variable "gmail_user" {
  description = "Gmail account that sends the reports."
  type        = string
}

variable "gmail_app_password" {
  description = "Gmail app password."
  type        = string
  sensitive   = true
}

variable "report_fallback_to" {
  description = "Recipient used when a report event has no email."
  type        = string
}
