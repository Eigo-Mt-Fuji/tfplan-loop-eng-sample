output "bastion_instance_id" {
  value = data.aws_instance.bastion.id
}

output "lambda_function_name" {
  value = module.ec2_login_notification.lambda_function_name
}

output "event_rule_name" {
  value = module.ec2_login_notification.event_rule_name
}
