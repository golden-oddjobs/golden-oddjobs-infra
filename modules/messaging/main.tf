locals {
  supabase_env = {
    SUPABASE_URL         = var.supabase_url
    SUPABASE_SERVICE_KEY = var.supabase_service_key
  }

  # Kept free of secrets: sensitive values cannot be used in for_each.
  functions = {
    "report-register" = { name = "informe-registrar", timeout = 10, memory = 128 }
    "report-generate" = { name = "informe-generar", timeout = 30, memory = 256 }
    "log-writer"      = { name = "golden-log-writer", timeout = 10, memory = 128 }
    "purchases"       = { name = "golden-purchases", timeout = 10, memory = 128 }
    "unlock"          = { name = "golden-unlock", timeout = 10, memory = 128 }
    "audit-reader"    = { name = "golden-audit-reader", timeout = 10, memory = 128 }
  }

  function_env = {
    "report-register" = local.supabase_env
    "report-generate" = merge(local.supabase_env, {
      GMAIL_USER         = var.gmail_user
      GMAIL_APP_PASSWORD = var.gmail_app_password
      MAIL_TO            = var.report_fallback_to
    })
    "log-writer" = { LOG_TABLE = var.operation_log_table }
    "purchases"  = local.supabase_env
    "unlock"     = local.supabase_env
    "audit-reader" = {
      LOG_TABLE   = var.operation_log_table
      ACTOR_INDEX = var.operation_log_index
    }
  }

  queues = {
    "informe-cola-1" = { function = "report-register" }
    "informe-cola-2" = { function = "report-generate" }
  }
}

resource "aws_sns_topic" "report" {
  name = "informe-topic"
}

resource "aws_sqs_queue" "dlq" {
  for_each = local.queues

  name                      = "${each.key}-dlq"
  message_retention_seconds = 1209600
  sqs_managed_sse_enabled   = true
}

resource "aws_sqs_queue" "report" {
  for_each = local.queues

  name                       = each.key
  visibility_timeout_seconds = max(60, 6 * local.functions[each.value.function].timeout)
  message_retention_seconds  = 345600
  sqs_managed_sse_enabled    = true

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq[each.key].arn
    maxReceiveCount     = 3
  })
}

data "aws_iam_policy_document" "sns_to_sqs" {
  for_each = local.queues

  statement {
    sid       = "AllowInformeTopic"
    actions   = ["sqs:SendMessage"]
    resources = [aws_sqs_queue.report[each.key].arn]

    principals {
      type        = "Service"
      identifiers = ["sns.amazonaws.com"]
    }

    condition {
      test     = "ArnEquals"
      variable = "aws:SourceArn"
      values   = [aws_sns_topic.report.arn]
    }
  }
}

resource "aws_sqs_queue_policy" "report" {
  for_each = local.queues

  queue_url = aws_sqs_queue.report[each.key].id
  policy    = data.aws_iam_policy_document.sns_to_sqs[each.key].json
}

resource "aws_sns_topic_subscription" "report" {
  for_each = local.queues

  topic_arn = aws_sns_topic.report.arn
  protocol  = "sqs"
  endpoint  = aws_sqs_queue.report[each.key].arn

  raw_message_delivery = false

  depends_on = [aws_sqs_queue_policy.report]
}

data "archive_file" "function" {
  for_each = local.functions

  type        = "zip"
  source_dir  = "${var.lambdas_source_dir}/${each.key}"
  output_path = "${path.root}/.build/${each.key}.zip"
}

resource "aws_cloudwatch_log_group" "function" {
  for_each = local.functions

  name              = "/aws/lambda/${each.value.name}"
  retention_in_days = var.log_retention_days
}

resource "aws_lambda_function" "this" {
  for_each = local.functions

  function_name    = each.value.name
  description      = "Golden-Oddjobs ${each.key}"
  role             = var.lambda_role_arn
  runtime          = "nodejs22.x"
  handler          = "index.handler"
  architectures    = ["x86_64"]
  timeout          = each.value.timeout
  memory_size      = each.value.memory
  filename         = data.archive_file.function[each.key].output_path
  source_code_hash = data.archive_file.function[each.key].output_base64sha256

  environment {
    variables = local.function_env[each.key]
  }

  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.function[each.key].name
  }

  depends_on = [aws_cloudwatch_log_group.function]
}

resource "aws_lambda_event_source_mapping" "report" {
  for_each = local.queues

  event_source_arn        = aws_sqs_queue.report[each.key].arn
  function_name           = aws_lambda_function.this[each.value.function].arn
  batch_size              = 5
  function_response_types = ["ReportBatchItemFailures"]
  enabled                 = true
}
