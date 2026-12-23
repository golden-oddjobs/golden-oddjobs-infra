variable "state_passphrase" {
  description = "Passphrase that encrypts state and plan files."
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.state_passphrase) >= 16
    error_message = "The passphrase must be at least 16 characters long."
  }
}

variable "aws_region" {
  description = "AWS region."
  type        = string
  default     = "us-east-1"
}

variable "availability_zone" {
  description = "Availability zone of the public subnet."
  type        = string
  default     = "us-east-1a"
}

variable "vpc_cidr" {
  description = "VPC CIDR block."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "Public subnet CIDR block."
  type        = string
  default     = "10.0.0.0/24"
}

variable "admin_cidr" {
  description = "CIDR allowed to reach Kafka UI and SSH."
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && var.admin_cidr != "0.0.0.0/0"
    error_message = "Must be a valid, restricted CIDR block such as 203.0.113.10/32."
  }
}

variable "ssh_key_name" {
  description = "EC2 key pair for SSH. Port 22 stays closed when null."
  type        = string
  default     = null
}

variable "apps_instance_type" {
  description = "Instance type of the apps host."
  type        = string
  default     = "t2.small"
}

variable "kafka_instance_type" {
  description = "Instance type of the Kafka host."
  type        = string
  default     = "t3.small"
}

variable "env_delivery" {
  description = "How instances receive their .env file: ssm or user_data."
  type        = string
  default     = "ssm"

  validation {
    condition     = contains(["ssm", "user_data"], var.env_delivery)
    error_message = "env_delivery must be ssm or user_data."
  }
}

variable "github_org" {
  description = "GitHub organization that owns the repositories and runners."
  type        = string
  default     = "golden-oddjobs"
}

variable "github_runner_pat" {
  description = "Fine-grained PAT with read and write access to organization self-hosted runners."
  type        = string
  sensitive   = true
}

variable "github_runner_version" {
  description = "actions/runner version."
  type        = string
  default     = "2.339.1"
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

variable "supabase_db_session_url" {
  description = "JDBC URL of the Supabase session pooler."
  type        = string
}

variable "supabase_db_transaction_url" {
  description = "JDBC URL of the Supabase transaction pooler."
  type        = string
}

variable "supabase_db_user" {
  description = "PostgreSQL user."
  type        = string
}

variable "supabase_db_password" {
  description = "PostgreSQL password."
  type        = string
  sensitive   = true

  validation {
    condition     = !strcontains(var.supabase_db_password, "'")
    error_message = "The password cannot contain single quotes."
  }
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

variable "frontend_url" {
  description = "Public URL of the frontend, without a trailing slash."
  type        = string

  validation {
    condition     = startswith(var.frontend_url, "https://") && !endswith(var.frontend_url, "/")
    error_message = "Must start with https:// and have no trailing slash."
  }
}

variable "manage_vercel" {
  description = "Whether to manage the frontend environment variables in Vercel."
  type        = bool
  default     = true
}

variable "vercel_project_name" {
  description = "Vercel project name."
  type        = string
  default     = "frontend-golden-oddjobs"
}

variable "vercel_team" {
  description = "Vercel team slug or ID. Null for a personal account."
  type        = string
  default     = null
}

variable "demo_user_emails" {
  description = "Email of each demo user by role. Defaults to plus-aliases of gmail_user."
  type        = map(string)
  default     = {}
}

variable "alarm_email" {
  description = "Email subscribed to the CloudWatch alarms. No subscription when empty."
  type        = string
  default     = ""
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days."
  type        = number
  default     = 14
}

variable "container_logs_to_cloudwatch" {
  description = "Whether to ship container logs to CloudWatch."
  type        = bool
  default     = true
}

variable "lambdas_source_dir" {
  description = "Path to the lambdas directory of golden-oddjobs-lambdas."
  type        = string
  default     = "../../../golden-oddjobs-lambdas/lambdas"
}
