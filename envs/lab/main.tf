# Learner Lab accounts cannot create IAM roles, so the provided ones are reused.
data "aws_iam_role" "lab" {
  name = "LabRole"
}

data "aws_iam_instance_profile" "lab" {
  name = "LabInstanceProfile"
}

resource "random_password" "api_secret" {
  length  = 48
  special = false
}

resource "random_password" "kafka_ui" {
  length  = 24
  special = false
}

locals {
  frontend_origins = ["http://localhost:5173", var.frontend_url]

  apps_private_ip  = cidrhost(var.public_subnet_cidr, 35)
  kafka_private_ip = cidrhost(var.public_subnet_cidr, 222)

  demo_roles = ["admin", "solicitante", "desarrollador"]
  demo_user_emails = {
    for role in local.demo_roles :
    role => lookup(var.demo_user_emails, role, replace(var.gmail_user, "@", "+${role}@"))
  }
}

module "network" {
  source = "../../modules/network"

  vpc_cidr           = var.vpc_cidr
  public_subnet_cidr = var.public_subnet_cidr
  availability_zone  = var.availability_zone
  admin_cidr         = var.admin_cidr
  allow_ssh          = var.ssh_key_name != null
}

module "data" {
  source = "../../modules/data"
}

module "messaging" {
  source = "../../modules/messaging"

  lambda_role_arn      = data.aws_iam_role.lab.arn
  lambdas_source_dir   = abspath("${path.root}/${var.lambdas_source_dir}")
  log_retention_days   = var.log_retention_days
  operation_log_table  = module.data.operation_log_table_name
  operation_log_index  = module.data.operation_log_actor_index
  supabase_url         = var.supabase_url
  supabase_service_key = var.supabase_service_key
  gmail_user           = var.gmail_user
  gmail_app_password   = var.gmail_app_password
  report_fallback_to   = var.gmail_user
}

module "identity_api" {
  source = "../../modules/identity_api"

  aws_region          = var.aws_region
  frontend_origins    = local.frontend_origins
  api_secret          = random_password.api_secret.result
  apps_public_ip      = module.network.apps_public_ip
  kafka_public_ip     = module.network.kafka_public_ip
  audit_function_name = module.messaging.function_names["audit-reader"]
  audit_invoke_arn    = module.messaging.function_invoke_arns["audit-reader"]
  log_retention_days  = var.log_retention_days
  demo_user_emails    = local.demo_user_emails
}

module "config" {
  source = "../../modules/config"

  enabled           = var.env_delivery == "ssm"
  github_runner_pat = var.github_runner_pat

  apps_env = {
    AWS_REGION                = var.aws_region
    SUPABASE_DB_URL           = var.supabase_db_session_url
    SUPABASE_DB_USER          = var.supabase_db_user
    SUPABASE_DB_PASSWORD      = var.supabase_db_password
    COGNITO_USER_POOL_ID      = module.identity_api.user_pool_id
    COGNITO_APP_CLIENT_ID     = module.identity_api.client_id
    CORS_ALLOWED_ORIGINS      = join(",", local.frontend_origins)
    MESSAGING_PROVIDER        = "sns"
    SNS_TOPIC_ARN             = module.messaging.report_topic_arn
    API_SECRET                = random_password.api_secret.result
    BFF_ENFORCE_SECRET_ON_ALL = "true"
    KAFKA_BOOTSTRAP_SERVERS   = "${local.kafka_private_ip}:9092"
    EVENTS_ENABLED            = "true"
  }

  kafka_env = {
    KAFKA_PRIVATE_IP      = local.kafka_private_ip
    KAFKA_UI_USER         = "admin"
    KAFKA_UI_PASSWORD     = random_password.kafka_ui.result
    LOG_WRITER_FUNCTION   = module.messaging.function_names["log-writer"]
    PURCHASES_FUNCTION    = module.messaging.function_names["purchases"]
    UNLOCK_FUNCTION       = module.messaging.function_names["unlock"]
    SUPABASE_DB_URL       = var.supabase_db_transaction_url
    SUPABASE_DB_USER      = var.supabase_db_user
    SUPABASE_DB_PASSWORD  = var.supabase_db_password
    COGNITO_USER_POOL_ID  = module.identity_api.user_pool_id
    COGNITO_APP_CLIENT_ID = module.identity_api.client_id
    API_SECRET            = random_password.api_secret.result
    REQUESTS_SERVICE_URL  = "http://${local.apps_private_ip}:8081"
  }
}

module "compute" {
  source = "../../modules/compute"

  aws_region            = var.aws_region
  subnet_id             = module.network.public_subnet_id
  instance_profile_name = data.aws_iam_instance_profile.lab.name
  ssh_key_name          = var.ssh_key_name
  log_retention_days    = var.log_retention_days
  container_logs        = var.container_logs_to_cloudwatch
  github_org            = var.github_org
  github_runner_version = var.github_runner_version

  env_delivery      = var.env_delivery
  env_param_names   = module.config.env_param_names
  pat_param_name    = module.config.pat_param_name
  env_contents      = module.config.env_contents
  github_runner_pat = var.github_runner_pat

  instances = {
    apps = {
      instance_type     = var.apps_instance_type
      private_ip        = local.apps_private_ip
      security_group_id = module.network.apps_security_group_id
      eip_allocation_id = module.network.apps_eip_allocation_id
      public_ip         = module.network.apps_public_ip
    }
    kafka = {
      instance_type     = var.kafka_instance_type
      private_ip        = local.kafka_private_ip
      security_group_id = module.network.kafka_security_group_id
      eip_allocation_id = module.network.kafka_eip_allocation_id
      public_ip         = module.network.kafka_public_ip
    }
  }

  # Hosts read their configuration from SSM on first boot.
  depends_on = [module.config]
}

module "observability" {
  source = "../../modules/observability"

  aws_region     = var.aws_region
  alarm_email    = var.alarm_email
  instance_ids   = module.compute.instance_ids
  function_names = module.messaging.function_names
  dlq_names      = module.messaging.dlq_names
  report_queues  = module.messaging.queue_names
  api_id         = module.identity_api.api_id
  container_logs = module.compute.container_log_groups
}

module "frontend" {
  source = "../../modules/frontend"
  count  = var.manage_vercel ? 1 : 0

  project_name = var.vercel_project_name

  environment = {
    VITE_API_BASE_URL         = module.identity_api.api_endpoint
    VITE_USUARIOS_SERVICE_URL = module.identity_api.api_endpoint
    VITE_COGNITO_AUTHORITY    = module.identity_api.issuer_url
    VITE_COGNITO_USER_POOL_ID = module.identity_api.user_pool_id
    VITE_COGNITO_CLIENT_ID    = module.identity_api.client_id
    VITE_COGNITO_DOMAIN       = module.identity_api.hosted_ui_url
    VITE_COGNITO_REDIRECT_URI = "${var.frontend_url}/callback"
  }
}
