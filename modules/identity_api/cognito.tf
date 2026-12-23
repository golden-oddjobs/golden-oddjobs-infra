resource "aws_cognito_user_pool" "this" {
  name                     = "golden-oddjobs-users"
  username_attributes      = ["email"]
  auto_verified_attributes = ["email"]
  deletion_protection      = "INACTIVE"

  password_policy {
    minimum_length                   = 8
    require_lowercase                = true
    require_uppercase                = true
    require_numbers                  = true
    require_symbols                  = false
    temporary_password_validity_days = 7
  }

  account_recovery_setting {
    recovery_mechanism {
      name     = "verified_email"
      priority = 1
    }
  }

  email_configuration {
    email_sending_account = "COGNITO_DEFAULT"
  }

  verification_message_template {
    default_email_option = "CONFIRM_WITH_CODE"
    email_subject        = "Tu código de Golden-Oddjobs"
    email_message        = "Tu código de verificación es {####}"
  }

  schema {
    name                     = "rol"
    attribute_data_type      = "String"
    mutable                  = true
    developer_only_attribute = false

    string_attribute_constraints {
      min_length = 1
      max_length = 32
    }
  }
}

resource "aws_cognito_user_group" "this" {
  for_each = {
    ADMIN         = "Supervises, requests reports and audits"
    SOLICITANTE   = "Publishes requests, pays and downloads"
    DESARROLLADOR = "Accepts requests and delivers them"
  }

  user_pool_id = aws_cognito_user_pool.this.id
  name         = each.key
  description  = each.value
}

resource "random_string" "domain_suffix" {
  length  = 6
  upper   = false
  special = false
}

resource "aws_cognito_user_pool_domain" "this" {
  domain                = "golden-oddjobs-${random_string.domain_suffix.result}"
  user_pool_id          = aws_cognito_user_pool.this.id
  managed_login_version = 1
}

resource "aws_cognito_user_pool_client" "spa" {
  name         = "golden-oddjobs-spa"
  user_pool_id = aws_cognito_user_pool.this.id

  generate_secret                      = false
  allowed_oauth_flows_user_pool_client = true
  allowed_oauth_flows                  = ["code"]
  allowed_oauth_scopes                 = ["openid", "email", "profile"]
  supported_identity_providers         = ["COGNITO"]
  callback_urls                        = [for o in var.frontend_origins : "${o}/callback"]
  logout_urls                          = [for o in var.frontend_origins : "${o}/login"]

  explicit_auth_flows           = ["ALLOW_USER_SRP_AUTH", "ALLOW_REFRESH_TOKEN_AUTH"]
  prevent_user_existence_errors = "ENABLED"
  enable_token_revocation       = true

  access_token_validity  = 60
  id_token_validity      = 60
  refresh_token_validity = 30

  token_validity_units {
    access_token  = "minutes"
    id_token      = "minutes"
    refresh_token = "days"
  }
}

locals {
  demo_groups = {
    admin         = "ADMIN"
    solicitante   = "SOLICITANTE"
    desarrollador = "DESARROLLADOR"
  }
}

resource "random_password" "demo" {
  for_each = local.demo_groups

  length      = 16
  special     = false
  min_upper   = 2
  min_lower   = 2
  min_numeric = 2
}

resource "aws_cognito_user" "demo" {
  for_each = local.demo_groups

  user_pool_id   = aws_cognito_user_pool.this.id
  username       = var.demo_user_emails[each.key]
  password       = random_password.demo[each.key].result
  message_action = "SUPPRESS"

  attributes = {
    email          = var.demo_user_emails[each.key]
    email_verified = true
    rol            = each.value
  }
}

resource "aws_cognito_user_in_group" "demo" {
  for_each = local.demo_groups

  user_pool_id = aws_cognito_user_pool.this.id
  group_name   = aws_cognito_user_group.this[each.value].name
  username     = aws_cognito_user.demo[each.key].username
}
