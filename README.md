# tfplan-loop-eng-sample

ループエンジニアリング検証用サンプルリポジトリ。

生成AIに Terraform の修正を依頼したとき、「修正 → `terraform plan` 実行 → 警告/エラーのトリアージ →
（必要なら）再修正」までを一貫して任せられるかを、**実AWS・実GitLab CIに触れずローカルだけで**
確認するための題材です。

- 実AWS/実GitLab CIに対して回すループ: `.claude/skills/tfplan-loop`（`enduser-discarder` 専用、別リポジトリ管理）
- **ローカル/LocalStackに対して回すループ（このリポジトリ）**: `.claude/skills/tfplan-loop-local`

## 題材

特定の踏み台EC2インスタンスへの AWS SSM StartSession（＝踏み台への接続イベント）を検知して、
EventBridge → Lambda 経由で Slack に通知する構成。

```
SSM StartSession (CloudTrail経由のAPIコール)
        │
        ▼
EventBridge Rule (source=aws.ssm, eventName=StartSession, target=踏み台instance-id)
        │
        ▼
Lambda (ssm_session_notifier)
        │
        ▼
Slack Incoming Webhook
```

## ディレクトリ構成

```
infra/
├── envs/local/bastion-session-alert/   # ローカル検証環境（local backend + LocalStack向けprovider）
└── modules/bastion-session-alert/      # 再利用可能なモジュール本体
lambda/ssm_session_notifier/            # Lambda関数のソース（Python, 標準ライブラリのみ）
docker/localstack/docker-compose.yml    # LocalStackコンテナ定義
.claude/skills/tfplan-loop-local/       # ループを回すためのSkill定義（本検証の本体）
```

## クイックスタート

```bash
# 1. LocalStack起動
docker compose -f docker/localstack/docker-compose.yml up -d
curl -s http://localhost:4566/_localstack/health | jq

# 2. terraform実行（LocalStackをAWSの代わりに叩く）
cd infra/envs/local/bastion-session-alert
terraform init
terraform fmt -check -recursive ../../..
terraform validate
terraform plan

# 3. 後片付け
terraform destroy -auto-approve
cd -
docker compose -f docker/localstack/docker-compose.yml down -v
```

このループ（起動→init→fmt/validate→plan→トリアージ→修正→…→destroy）の自動化手順は
`.claude/skills/tfplan-loop-local/SKILL.md` に定義しています。
