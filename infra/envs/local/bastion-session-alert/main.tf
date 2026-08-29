# 実運用では既存の踏み台EC2をdata sourceで参照する想定だが、
# LocalStack単体でのplan/apply検証を自己完結させるため、ここでは簡易EC2を新規作成する。
resource "aws_instance" "bastion" {
  ami           = var.bastion_ami
  instance_type = "t3.micro"

  tags = {
    Name = "${var.project}-${var.env}-bastion"
  }
}

module "bastion_alert" {
  source = "../../../modules/bastion-session-alert"

  project             = var.project
  env                 = var.env
  bastion_instance_id = aws_instance.bastion.id
  slack_webhook_url   = var.slack_webhook_url
  log_retention_days  = var.log_retention_days
  lambda_source_dir   = "${path.module}/../../../../lambda/ssm_session_notifier"
}
