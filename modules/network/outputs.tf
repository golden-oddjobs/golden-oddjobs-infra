output "vpc_id" {
  description = "VPC ID."
  value       = aws_vpc.this.id
}

output "public_subnet_id" {
  description = "Public subnet ID."
  value       = aws_subnet.public.id
}

output "apps_security_group_id" {
  description = "Security group ID of the apps host."
  value       = aws_security_group.apps.id
}

output "kafka_security_group_id" {
  description = "Security group ID of the Kafka host."
  value       = aws_security_group.kafka.id
}

output "apps_eip_allocation_id" {
  description = "Elastic IP allocation ID of the apps host."
  value       = aws_eip.apps.allocation_id
}

output "kafka_eip_allocation_id" {
  description = "Elastic IP allocation ID of the Kafka host."
  value       = aws_eip.kafka.allocation_id
}

output "apps_public_ip" {
  description = "Elastic IP of the apps host."
  value       = aws_eip.apps.public_ip
}

output "kafka_public_ip" {
  description = "Elastic IP of the Kafka host."
  value       = aws_eip.kafka.public_ip
}
