variable "project_name" {
  description = "Vercel project name."
  type        = string
}

variable "git_ref" {
  description = "Branch to deploy."
  type        = string
  default     = "main"
}

variable "environment" {
  description = "Frontend environment variables."
  type        = map(string)
}
