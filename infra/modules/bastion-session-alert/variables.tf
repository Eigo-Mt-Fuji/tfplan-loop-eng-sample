variable "project" {
  type        = string
  description = "プロジェクト名（命名規則 {project}-{env}-{component}-{resource} に使用）"
}

variable "env" {
  type        = string
  description = "環境名（例: local, dev, stg, prod）"
}

variable "bastion_instance_id" {
  type        = string
  description = "監視対象の踏み台EC2インスタンスID。EventBridgeのイベントパターンでこのIDにマッチしたStartSessionのみ拾う"
}

variable "slack_webhook_url" {
  type        = string
  description = "通知先SlackのIncoming Webhook URL"
  sensitive   = true
}

variable "log_retention_days" {
  type        = number
  description = "Lambda用CloudWatch Logsの保持日数"
  default     = 14
}

variable "lambda_source_dir" {
  type        = string
  description = "Lambdaソースコードのディレクトリパス"
}
