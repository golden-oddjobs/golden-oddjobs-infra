variable "vpc_cidr" {
  description = "VPC CIDR block."
  type        = string
}

variable "public_subnet_cidr" {
  description = "Public subnet CIDR block."
  type        = string
}

variable "availability_zone" {
  description = "Availability zone of the public subnet."
  type        = string
}

variable "admin_cidr" {
  description = "CIDR allowed to reach Kafka UI and SSH."
  type        = string
}

variable "allow_ssh" {
  description = "Whether to allow SSH from admin_cidr."
  type        = bool
  default     = false
}
