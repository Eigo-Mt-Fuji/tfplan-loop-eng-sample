variable "project" {
  type    = string
  default = "sample"
}

variable "env" {
  type    = string
  default = "local"
}

variable "aws_region" {
  type    = string
  default = "ap-northeast-1"
}

variable "localstack_endpoint" {
  type        = string
  description = "LocalStackのエンドポイント（docker-compose.ymlのポート設定と合わせる）"
  default     = "http://localhost:4566"
}

variable "bastion_instance_id" {
  type        = string
  description = "監視対象の既存踏み台EC2インスタンスID。新規作成はせずdata sourceで参照する。ローカル検証時はLocalStack上に事前に同IDのインスタンスを用意すること"
}

variable "slack_webhook_url" {
  type        = string
  description = "検証用のダミーSlack Webhook URL。ローカル検証では実送信しない想定。実Webhookを使う場合は環境変数(TF_VAR_slack_webhook_url)かgitignore対象のtfvarsで上書きすること"
  default     = "https://example.invalid/dummy-slack-webhook"
  sensitive   = true
}

variable "log_retention_days" {
  type    = number
  default = 14
}
