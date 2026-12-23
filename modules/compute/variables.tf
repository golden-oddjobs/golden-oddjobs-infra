variable "aws_region" {
  description = "AWS region."
  type        = string
}

variable "subnet_id" {
  description = "Subnet ID."
  type        = string
}

variable "instance_profile_name" {
  description = "Instance profile name."
  type        = string
}

variable "ssh_key_name" {
  description = "EC2 key pair for SSH."
  type        = string
  default     = null
}

variable "instances" {
  description = "Hosts by role."
  type = map(object({
    instance_type     = string
    private_ip        = string
    security_group_id = string
    eip_allocation_id = string
    public_ip         = string
  }))

  validation {
    condition     = alltrue([for k in keys(var.instances) : contains(["apps", "kafka"], k)])
    error_message = "Host roles must be apps or kafka."
  }
}

variable "log_retention_days" {
  description = "Log retention in days."
  type        = number
}

variable "container_logs" {
  description = "Whether to ship container logs to CloudWatch."
  type        = bool
}

variable "github_org" {
  description = "GitHub organization."
  type        = string
}

variable "github_runner_version" {
  description = "actions/runner version."
  type        = string
}

variable "compose_version" {
  description = "Docker Compose plugin version."
  type        = string
  default     = "v2.40.3"
}

variable "buildx_version" {
  description = "Docker Buildx plugin version."
  type        = string
  default     = "v0.39.1"
}

variable "env_delivery" {
  description = "How instances receive their .env file: ssm or user_data."
  type        = string
}

variable "env_param_names" {
  description = "SSM parameter name of each host's .env file."
  type        = map(string)
}

variable "pat_param_name" {
  description = "SSM parameter name of the GitHub PAT."
  type        = string
}

variable "env_contents" {
  description = "Rendered .env file of each host."
  type        = map(string)
  sensitive   = true
}

variable "github_runner_pat" {
  description = "GitHub PAT used to register the runners."
  type        = string
  sensitive   = true
}
