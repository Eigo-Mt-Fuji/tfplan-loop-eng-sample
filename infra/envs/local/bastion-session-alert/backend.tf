# aws-patterns.md の標準はS3backend+DynamoDBロックだが、
# LocalStackでのplan検証ループを素早く回すため、ここでは意図的にlocal backendを使う。
# 実AWS/共有環境（dev/stg/prod）に昇格する際はS3backendへ切り替えること。
terraform {
  backend "local" {
    path = "terraform.tfstate"
  }
}
