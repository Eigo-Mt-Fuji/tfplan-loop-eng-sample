output "lambda_function_name" {
  value = aws_lambda_function.notifier.function_name
}

output "lambda_function_arn" {
  value = aws_lambda_function.notifier.arn
}

output "event_rule_name" {
  value = aws_cloudwatch_event_rule.ssm_start_session.name
}

output "event_rule_arn" {
  value = aws_cloudwatch_event_rule.ssm_start_session.arn
}
