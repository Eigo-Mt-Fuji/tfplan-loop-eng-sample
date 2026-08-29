# 踏み台EC2は新規作成せず、既存の（運用中の）インスタンスIDをdata sourceで参照する。
# ローカル検証では、あらかじめLocalStack上に同IDのインスタンスを用意しておくこと
# （例: `aws --endpoint-url=$LOCALSTACK_ENDPOINT ec2 run-instances ...` で先に作成し、
#   そのinstance-idを var.bastion_instance_id に渡す）。
data "aws_instance" "bastion" {
  instance_id = var.bastion_instance_id
}

module "ec2_login_notification" {
  source = "../../../modules/ec2-login-notification"

  project             = var.project
  env                 = var.env
  bastion_instance_id = data.aws_instance.bastion.id
  slack_webhook_url   = var.slack_webhook_url
  log_retention_days  = var.log_retention_days
  lambda_source_dir   = "${path.module}/../../../../lambda/ssm_session_notifier"
}
