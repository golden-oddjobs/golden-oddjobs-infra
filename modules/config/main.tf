locals {
  env_contents = {
    apps  = join("\n", [for k in sort(keys(var.apps_env)) : "${k}='${var.apps_env[k]}'"])
    kafka = join("\n", [for k in sort(keys(var.kafka_env)) : "${k}='${var.kafka_env[k]}'"])
  }

  param_prefix = "/golden-oddjobs"
}

resource "aws_ssm_parameter" "dotenv" {
  for_each = var.enabled ? toset(["apps", "kafka"]) : toset([])

  name        = "${local.param_prefix}/${each.key}/dotenv"
  description = "Docker Compose environment of the ${each.key} host"
  type        = "SecureString"
  tier        = "Standard"
  value       = local.env_contents[each.key]
}

resource "aws_ssm_parameter" "github_runner_pat" {
  count = var.enabled ? 1 : 0

  name        = "${local.param_prefix}/ci/github-runner-pat"
  description = "PAT used to register the self-hosted runners"
  type        = "SecureString"
  tier        = "Standard"
  value       = var.github_runner_pat
}
