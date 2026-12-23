resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "golden-oddjobs-vpc" }
}

resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "golden-oddjobs-default-deny" }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "golden-oddjobs-igw" }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = false

  tags = { Name = "golden-oddjobs-public" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  tags = { Name = "golden-oddjobs-public" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_eip" "apps" {
  domain     = "vpc"
  depends_on = [aws_internet_gateway.this]

  tags = { Name = "golden-oddjobs-apps" }
}

resource "aws_eip" "kafka" {
  domain     = "vpc"
  depends_on = [aws_internet_gateway.this]

  tags = { Name = "golden-oddjobs-kafka" }
}

resource "aws_security_group" "apps" {
  name        = "golden-oddjobs-apps"
  description = "Apps host: ms-solicitudes, ms-usuarios and BFF"
  vpc_id      = aws_vpc.this.id

  tags = { Name = "golden-oddjobs-apps" }
}

# HTTP APIs have no fixed source IPs; services reject requests without x-api-secret.
resource "aws_vpc_security_group_ingress_rule" "apps_services" {
  security_group_id = aws_security_group.apps.id
  description       = "Spring Boot services, x-api-secret required"
  ip_protocol       = "tcp"
  from_port         = 8081
  to_port           = 8083
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "apps_ssh" {
  count = var.allow_ssh ? 1 : 0

  security_group_id = aws_security_group.apps.id
  description       = "SSH from admin CIDR"
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_ipv4         = var.admin_cidr
}

resource "aws_vpc_security_group_egress_rule" "apps_all" {
  security_group_id = aws_security_group.apps.id
  description       = "All outbound traffic"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_security_group" "kafka" {
  name        = "golden-oddjobs-kafka"
  description = "Kafka host: Kafka, Kafka UI, consumers and ms-payments"
  vpc_id      = aws_vpc.this.id

  tags = { Name = "golden-oddjobs-kafka" }
}

resource "aws_vpc_security_group_ingress_rule" "kafka_broker" {
  security_group_id            = aws_security_group.kafka.id
  description                  = "Kafka broker from the apps host"
  ip_protocol                  = "tcp"
  from_port                    = 9092
  to_port                      = 9092
  referenced_security_group_id = aws_security_group.apps.id
}

resource "aws_vpc_security_group_ingress_rule" "kafka_ui" {
  security_group_id = aws_security_group.kafka.id
  description       = "Kafka UI from admin CIDR"
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080
  cidr_ipv4         = var.admin_cidr
}

resource "aws_vpc_security_group_ingress_rule" "kafka_payments" {
  security_group_id = aws_security_group.kafka.id
  description       = "ms-payments, x-api-secret required"
  ip_protocol       = "tcp"
  from_port         = 8084
  to_port           = 8084
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "kafka_ssh" {
  count = var.allow_ssh ? 1 : 0

  security_group_id = aws_security_group.kafka.id
  description       = "SSH from admin CIDR"
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_ipv4         = var.admin_cidr
}

resource "aws_vpc_security_group_egress_rule" "kafka_all" {
  security_group_id = aws_security_group.kafka.id
  description       = "All outbound traffic"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}
