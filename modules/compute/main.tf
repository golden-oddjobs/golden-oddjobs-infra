data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_cloudwatch_log_group" "containers" {
  for_each = var.instances

  name              = "/golden-oddjobs/ec2/${each.key}"
  retention_in_days = var.log_retention_days
}

resource "aws_instance" "this" {
  for_each = var.instances

  ami                    = data.aws_ami.al2023.id
  instance_type          = each.value.instance_type
  subnet_id              = var.subnet_id
  private_ip             = each.value.private_ip
  vpc_security_group_ids = [each.value.security_group_id]
  iam_instance_profile   = var.instance_profile_name
  key_name               = var.ssh_key_name

  user_data = templatefile("${path.module}/templates/bootstrap.sh.tftpl", {
    role                = each.key
    region              = var.aws_region
    github_org          = var.github_org
    public_ip           = each.value.public_ip
    env_delivery        = var.env_delivery
    env_param_name      = var.env_param_names[each.key]
    pat_param_name      = var.pat_param_name
    env_b64             = var.env_delivery == "user_data" ? base64encode(var.env_contents[each.key]) : ""
    pat_b64             = var.env_delivery == "user_data" ? base64encode(var.github_runner_pat) : ""
    runner_version      = var.github_runner_version
    compose_version     = var.compose_version
    buildx_version      = var.buildx_version
    container_logs      = var.container_logs ? "true" : "false"
    container_log_group = aws_cloudwatch_log_group.containers[each.key].name
  })
  user_data_replace_on_change = false

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
    # Containers are one network hop further than the host.
    http_put_response_hop_limit = 2
  }

  credit_specification {
    cpu_credits = "standard"
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = 30
    encrypted             = true
    delete_on_termination = true
  }

  tags = { Name = each.key == "kafka" ? "golden-kafka" : "golden-${each.key}" }

  lifecycle {
    ignore_changes = [ami, user_data]
  }
}

resource "aws_eip_association" "this" {
  for_each = var.instances

  instance_id   = aws_instance.this[each.key].id
  allocation_id = each.value.eip_allocation_id
}
