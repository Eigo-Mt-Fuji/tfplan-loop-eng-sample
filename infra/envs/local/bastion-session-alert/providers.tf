terraform {
  required_version = ">= 1.16.0"

  required_providers {
    aws = {
      source = "hashicorp/aws"
      # v6.21.0でLambdaのpython3.14ランタイムがサポートされたため、それ以降に固定
      # (参照: https://github.com/hashicorp/terraform-provider-aws/issues/44984)
      version = ">= 6.21.0, < 7.0.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
  }
}

# LocalStackをAWSの代わりに叩くためのprovider設定。
# 本物のAWS認証情報は一切不要（ダミー値で良い）。
provider "aws" {
  region                      = var.aws_region
  access_key                  = "test"
  secret_key                  = "test"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true
  s3_use_path_style           = true

  endpoints {
    ec2            = var.localstack_endpoint
    lambda         = var.localstack_endpoint
    events         = var.localstack_endpoint
    iam            = var.localstack_endpoint
    logs           = var.localstack_endpoint
    sts            = var.localstack_endpoint
    cloudwatch     = var.localstack_endpoint
    secretsmanager = var.localstack_endpoint
  }
}
