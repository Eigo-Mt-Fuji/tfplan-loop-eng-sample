output "bastion_instance_id" {
  value = aws_instance.bastion.id
}

output "lambda_function_name" {
  value = module.bastion_alert.lambda_function_name
}

output "event_rule_name" {
  value = module.bastion_alert.event_rule_name
}
