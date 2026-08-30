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
└── modules/ec2-login-notification/     # 再利用可能なモジュール本体
lambda/ssm_session_notifier/            # Lambda関数のソース（Python, 標準ライブラリのみ）
docker/localstack/docker-compose.yml    # LocalStackコンテナ定義
.claude/skills/tfplan-loop-local/       # ループを回すためのSkill定義（本検証の本体）
```

## 事前準備（初回のみ）

1. https://app.localstack.cloud でアカウント登録（非商用の個人検証ならHobby=無料プランでよい）
2. https://app.localstack.cloud/workspace/auth-tokens でAuth Tokenを発行
3. `docker/localstack/.env.example` を `docker/localstack/.env` にコピーし、`LOCALSTACK_AUTH_TOKEN`に値を設定
   （`.env`はgitignore対象。値をコミットしたり会話・AIに貼り付けたりしないこと）
4. terraform-mcp-server（Terraform Registryのリソース定義を参照するMCPサーバ）を起動し、Claude Codeに登録する
   （認証不要。マシン単位のセットアップなので`.mcp.json`には含めず、`claude mcp add`の`user`スコープで登録する）:
   ```bash
   docker run -d --name terraform-mcp-server -p 8080:8080 --restart unless-stopped \
     -e TRANSPORT_MODE=streamable-http -e TRANSPORT_HOST=0.0.0.0 hashicorp/terraform-mcp-server
   claude mcp add --scope user --transport http terraform http://localhost:8080/mcp
   ```
   `implementer`ロール（`.claude/agents/implementer.md`）がコード修正時にこれ（`mcp__terraform__*`）を使う。

## クイックスタート

```bash
# 1. LocalStack起動
docker compose -f docker/localstack/docker-compose.yml up -d
curl -s http://localhost:4566/_localstack/health | jq

# 2. 踏み台EC2は新規作成せず既存参照なので、ローカル検証用に「既存インスタンス」を先に用意する
BASTION_ID=$(aws --endpoint-url=http://localhost:4566 ec2 run-instances \
  --image-id ami-0c55b159cbfafe1f0 --instance-type t3.micro --region ap-northeast-1 \
  --query 'Instances[0].InstanceId' --output text)

# 3. terraform実行（LocalStackをAWSの代わりに叩く）
cd infra/envs/local/bastion-session-alert
terraform init
terraform fmt -check -recursive ../../..
terraform validate
terraform plan -var="bastion_instance_id=$BASTION_ID"

# 4. 後片付け
terraform destroy -auto-approve -var="bastion_instance_id=$BASTION_ID"
cd -
docker compose -f docker/localstack/docker-compose.yml down -v
```

このループ（起動→init→fmt/validate→plan→トリアージ→修正→…→destroy）の自動化手順は
`.claude/skills/tfplan-loop-local/SKILL.md` に定義しています。
