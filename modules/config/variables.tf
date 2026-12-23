variable "enabled" {
  description = "Whether to create the SSM parameters."
  type        = bool
}

variable "apps_env" {
  description = "Environment variables of the apps host."
  type        = map(string)
  sensitive   = true
}

variable "kafka_env" {
  description = "Environment variables of the Kafka host."
  type        = map(string)
  sensitive   = true
}

variable "github_runner_pat" {
  description = "GitHub PAT used to register the runners."
  type        = string
  sensitive   = true
}
