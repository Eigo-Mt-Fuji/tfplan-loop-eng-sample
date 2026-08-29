locals {
  name_prefix   = "${var.project}-${var.env}-bastion-alert"
  function_name = "${local.name_prefix}-notifier"
}

# ---------------------------------------------------------------------------
# Lambda: SSM StartSession を受けてSlackへ通知する
# ---------------------------------------------------------------------------

data "archive_file" "lambda_zip" {
  type        = "zip"
  source_dir  = var.lambda_source_dir
  output_path = "${path.module}/.build/${local.function_name}.zip"
}

resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${local.function_name}"
  retention_in_days = var.log_retention_days
}

resource "aws_iam_role" "lambda_exec" {
  name = "${local.name_prefix}-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "lambda_logs" {
  name = "${local.name_prefix}-lambda-logs"
  role = aws_iam_role.lambda_exec.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents",
      ]
      Resource = "${aws_cloudwatch_log_group.lambda.arn}:*"
    }]
  })
}

resource "aws_lambda_function" "notifier" {
  function_name    = local.function_name
  role             = aws_iam_role.lambda_exec.arn
  handler          = "index.handler"
  runtime          = "python3.14"
  filename         = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  timeout          = 10

  environment {
    variables = {
      SLACK_WEBHOOK_URL   = var.slack_webhook_url
      BASTION_INSTANCE_ID = var.bastion_instance_id
    }
  }

  depends_on = [
    aws_iam_role_policy.lambda_logs,
    aws_cloudwatch_log_group.lambda,
  ]
}

# ---------------------------------------------------------------------------
# EventBridge: 踏み台へのSSM StartSessionを検知する
#
# NOTE: 実AWS環境では「AWS API Call via CloudTrail」形式のイベントがEventBridgeに
# 配信されるためには、管理イベントを記録するCloudTrail証跡が有効になっている必要が
# ある(リージョンによっては証跡なしでも一部サービスは配信される)。この前提の妥当性は
# 実AWS側で別途確認すること。LocalStackでのplan/apply検証はリソース定義そのものの
# 妥当性確認が目的であり、この配信経路の動作までは保証しない。
# ---------------------------------------------------------------------------

resource "aws_cloudwatch_event_rule" "ssm_start_session" {
  name        = "${local.name_prefix}-ssm-start-session"
  description = "Detect SSM StartSession against the bastion instance ${var.bastion_instance_id}"

  event_pattern = jsonencode({
    source      = ["aws.ssm"]
    detail-type = ["AWS API Call via CloudTrail"]
    detail = {
      eventSource = ["ssm.amazonaws.com"]
      eventName   = ["StartSession"]
      requestParameters = {
        target = [var.bastion_instance_id]
      }
    }
  })
}

resource "aws_cloudwatch_event_target" "to_lambda" {
  rule = aws_cloudwatch_event_rule.ssm_start_session.name
  arn  = aws_lambda_function.notifier.arn
}

resource "aws_lambda_permission" "allow_eventbridge" {
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.notifier.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.ssm_start_session.arn
}
