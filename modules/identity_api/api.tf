locals {
  services = {
    solicitudes = { host = var.apps_public_ip, port = 8081 }
    usuarios    = { host = var.apps_public_ip, port = 8082 }
    bff         = { host = var.apps_public_ip, port = 8083 }
    payments    = { host = var.kafka_public_ip, port = 8084 }
  }

  routes = {
    "GET /api/health"                     = { service = "bff", jwt = false }
    "POST /api/informes"                  = { service = "bff", jwt = true }
    "GET /api/informes"                   = { service = "bff", jwt = true }
    "POST /api/solicitudes"               = { service = "solicitudes", jwt = true }
    "GET /api/solicitudes/mias"           = { service = "solicitudes", jwt = true }
    "GET /api/solicitudes/disponibles"    = { service = "solicitudes", jwt = true }
    "GET /api/solicitudes/asignadas"      = { service = "solicitudes", jwt = true }
    "GET /api/solicitudes/{id}"           = { service = "solicitudes", jwt = true }
    "GET /api/solicitudes/{id}/descarga"  = { service = "solicitudes", jwt = true }
    "POST /api/solicitudes/{id}/aceptar"  = { service = "solicitudes", jwt = true }
    "POST /api/solicitudes/{id}/entregar" = { service = "solicitudes", jwt = true }
    "GET /api/admin/solicitudes"          = { service = "solicitudes", jwt = true }
    "GET /api/usuarios/perfil"            = { service = "usuarios", jwt = true }
    "POST /api/auth/asignar-grupo"        = { service = "usuarios", jwt = false }
    "POST /api/pagos"                     = { service = "payments", jwt = true }
    "GET /api/pagos/mis-compras"          = { service = "payments", jwt = true }
  }
}

resource "aws_apigatewayv2_api" "this" {
  name          = "golden-oddjobs-api"
  protocol_type = "HTTP"
  description   = "Single entry point to the Golden-Oddjobs backend"

  cors_configuration {
    allow_origins = var.frontend_origins
    allow_methods = ["GET", "POST", "OPTIONS"]
    allow_headers = ["authorization", "content-type"]
    max_age       = 300
  }
}

resource "aws_apigatewayv2_authorizer" "cognito" {
  api_id           = aws_apigatewayv2_api.this.id
  name             = "cognito-jwt"
  authorizer_type  = "JWT"
  identity_sources = ["$request.header.Authorization"]

  jwt_configuration {
    issuer   = "https://${aws_cognito_user_pool.this.endpoint}"
    audience = [aws_cognito_user_pool_client.spa.id]
  }
}

resource "aws_apigatewayv2_integration" "service" {
  for_each = local.services

  api_id                 = aws_apigatewayv2_api.this.id
  description            = "ms-${each.key}"
  integration_type       = "HTTP_PROXY"
  integration_method     = "ANY"
  integration_uri        = "http://${each.value.host}:${each.value.port}"
  payload_format_version = "1.0"

  request_parameters = {
    "overwrite:header.x-api-secret" = var.api_secret
    "overwrite:path"                = "$request.path"
  }
}

resource "aws_apigatewayv2_integration" "audit" {
  api_id                 = aws_apigatewayv2_api.this.id
  description            = "golden-audit-reader"
  integration_type       = "AWS_PROXY"
  integration_uri        = var.audit_invoke_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "service" {
  for_each = local.routes

  api_id             = aws_apigatewayv2_api.this.id
  route_key          = each.key
  target             = "integrations/${aws_apigatewayv2_integration.service[each.value.service].id}"
  authorization_type = each.value.jwt ? "JWT" : "NONE"
  authorizer_id      = each.value.jwt ? aws_apigatewayv2_authorizer.cognito.id : null
}

resource "aws_apigatewayv2_route" "audit" {
  api_id             = aws_apigatewayv2_api.this.id
  route_key          = "GET /api/audit"
  target             = "integrations/${aws_apigatewayv2_integration.audit.id}"
  authorization_type = "JWT"
  authorizer_id      = aws_apigatewayv2_authorizer.cognito.id
}

resource "aws_lambda_permission" "audit" {
  statement_id  = "AllowApiGatewayAudit"
  action        = "lambda:InvokeFunction"
  function_name = var.audit_function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.this.execution_arn}/*/*/api/audit"
}

resource "aws_cloudwatch_log_group" "access" {
  name              = "/golden-oddjobs/api-gateway/access"
  retention_in_days = var.log_retention_days
}

resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.this.id
  name        = "$default"
  auto_deploy = true

  default_route_settings {
    throttling_burst_limit = 50
    throttling_rate_limit  = 20
  }

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.access.arn
    format = jsonencode({
      requestId      = "$context.requestId"
      ip             = "$context.identity.sourceIp"
      requestTime    = "$context.requestTime"
      routeKey       = "$context.routeKey"
      status         = "$context.status"
      latencyMs      = "$context.responseLatency"
      integrationMs  = "$context.integrationLatency"
      authorizerErr  = "$context.authorizer.error"
      integrationErr = "$context.integrationErrorMessage"
    })
  }
}
