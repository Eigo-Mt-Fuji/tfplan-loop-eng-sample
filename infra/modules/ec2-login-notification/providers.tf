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
