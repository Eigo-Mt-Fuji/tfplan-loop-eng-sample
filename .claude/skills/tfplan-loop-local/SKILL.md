---
name: tfplan-loop-local
description: このリポジトリで「LocalStack起動 → terraform init/fmt/validate → plan（必要ならapply） → 出力されたWarning/Errorのトリアージ → コード起因なら自動修正 → 再度plan」を実AWS・実GitLab CIに一切触れずローカルだけで回す。ユーザーが「ローカルでplanを検証して」「localstackで試して」等と求めたときに使う。実AWSへの適用は絶対にしない。
---

# tfplan-loop-local（LocalStack検証専用）

`terraform plan` の実行と、出力される警告・エラーのトリアージ・修正までを生成AI側に任せられるかを、
Docker上のLocalStackを相手に検証するためのスキル。実AWSアカウント・実GitLab CIには一切アクセスしない。

実AWS/実GitLab CIに対するループは別スキル `tfplan-loop` を使う（このスキルの対象外）。

## 前提定数（このリポジトリ固有）

- LocalStackコンテナ定義: `docker/localstack/docker-compose.yml`（edgeポート `4566`）
- 対象env: `infra/envs/local/<component>`（現状は `bastion-session-alert` のみ）
- backend: local backend（`terraform.tfstate` をenvディレクトリ直下に生成。S3ではない）
- 既定値: ヘルスチェック間隔 3秒 / 起動待ちタイムアウト 60秒 / 最大周回数 3

## ステップ0: プリフライト

1. `docker info` が通ること（Docker Desktop起動確認）
2. `terraform -version` が `>= 1.8.0` であること
3. 対象component決定: 引数省略時は `infra/envs/local/` 配下でユーザーに確認、または変更ファイルパスから自動判別
4. **実AWS認証情報（`AWS_ACCESS_KEY_ID` 等）が環境変数に設定されていないか確認する。**
   設定されていても本スキルのprovider設定はLocalStackのendpointを強制するため実AWSには飛ばないが、
   誤操作防止のため気づいたらユーザーに一言添える

## ステップ1: LocalStack起動

```bash
docker compose -f docker/localstack/docker-compose.yml up -d
```

ヘルスチェック（3秒間隔・最大20回=60秒でタイムアウト。`run_in_background` 推奨）:

```bash
for i in $(seq 1 20); do
  STATUS=$(curl -sS http://localhost:4566/_localstack/health | jq -r '.services.lambda // empty')
  [ -n "$STATUS" ] && [ "$STATUS" != "disabled" ] && { echo "READY"; break; }
  sleep 3
done
```

- 60秒待っても上がらなければ **非コード起因** としてループに入らず中断し、`docker compose logs` の末尾をユーザーに提示する

## ステップ2: ローカル静的チェック

```bash
cd infra/envs/local/<component>
terraform init
terraform fmt -check -recursive ../../..
terraform validate
```

- ここで落ちたら **コード起因** なので直してこのステップへ戻る（周回カウントには含めない。plan未実行のため）

## ステップ3: plan実行

```bash
terraform plan -out=tfplan.bin | tee /tmp/tfplan-local-<component>.log
```

- 実運用の`tfplan-loop`と異なり、ここではapplyまで行って良い（LocalStack内で完結し実害が無いため）。
  applyまで確認したい場合は `terraform apply tfplan.bin` を続けて実行する
- 出力は要約とWarning/Error行だけを読む。全文を会話に貼らない:
  ```bash
  grep -nE 'Error:|Warning:|Plan: |No changes' /tmp/tfplan-local-<component>.log
  ```

## ステップ4: トリアージ

### 4-0. 先に機械的ルールで判定する（Cを増やしすぎないための前処理）

以下は**ドキュメント化された客観ルール**であり、逸脱は判断を挟まず直接B（自動修正）として扱ってよい。
「命名規則から外れている気がする」のような曖昧判断でCへ逃がさないこと:

- 命名規則: `{project}-{env}-{component}-{resource}`（`terraform-aws-architect` skillの`aws-patterns.md`参照）
- ディレクトリ構成: `infra/envs/<env>/<component>` と `infra/modules/<module>` の分離、各ディレクトリの必須ファイル(`main.tf`/`variables.tf`/`outputs.tf`/`providers.tf`)
- `terraform fmt` の整形結果

このリポジトリ固有のルールが増えたら、都度ここに追記してCへの逃げ道を減らす。

### 4-1. Warning/Errorの分類

出力された各Warning/Errorを次の分類のどれかに必ず割り当ててから対応する。
4-0の機械的ルールに当てはまらず、かつ迷う場合のみCに倒す（Cは絞り込む方針。乱発しない）。

| 分類 | 意味 | 判定の目安 | 対応 |
|---|---|---|---|
| **A. 無視してよい** | LocalStack側の既知の制約・シミュレーション上のノイズで、実AWSでは発生しない | 例: LocalStack未実装のAPI属性に対する`Warning`、`s3_use_path_style`起因の非本質的な差分 | ログに記録し先へ進む。周回カウントに含めない |
| **B. 自動修正してよい** | Terraformコード自体の明確な誤り、または4-0の客観ルールからの逸脱 | 構文エラー、未定義変数、型不一致、必須引数欠落、`fmt`違反、リソース/属性名タイポ、命名規則違反 | その場で修正しステップ2へ戻る（周回カウント+1） |
| **C. 人に確認が必要** | 取り返しがつかない、または意図しない影響が疑われる**変更方向**のみに限定する | ①想定外の`to destroy`（特にRDS/S3/DynamoDB等データを持つリソース）②IAMポリシー・セキュリティグループ等の権限/公開範囲が**拡大**する変更（縮小方向はB扱いでよい）③コスト影響が大きいリソース種別/サイズの変更 ④4-0にもA/B/Dにも当てはまらない差分 | **自動修正せず** 該当箇所と理由・想定される影響を1〜2行でユーザーに提示して判断を仰ぐ |
| **D. 非コード起因（即中断）** | 環境側の問題でコードを直しても解決しない | LocalStack未起動/ヘルスチェック失敗、`connection refused`、providerダウンロード失敗、state lock | 修正ループに入らず原因と再現手順をユーザーに報告して中断 |
| **E. 実環境（intg等）での確認が必要** | Warning/Errorではなく、**LocalStackでは正しさを検証できない変更**であることの明示 | 後述4-2のチェックリストに1つでも該当 | plan/apply結果が成功でも「ローカル検証完了」で終わらせず、次段として `tfplan-loop`（実intg環境のCI）での確認を提案する |

- B判定で修正した場合は、何を・なぜ直したかを1行で記録してからステップ2へ戻る
- 同じエラーが2周連続で解消しない場合はB判定を疑い、C（人に確認）へ格上げする
- Cは「ユーザーに聞けば安全」という逃げ場ではない。4-0のルールでB判定できないか必ず先に検討し、それでも判断がつかないものだけを提示する

### 4-2. E判定チェックリスト（LocalStackでは検証しきれない項目）

plan/apply自体はErrorなく成功していても、差分が以下のいずれかに触れる場合は無条件でEを付ける
（LocalStack Community版の既知の制約に基づく機械的チェックであり、迷う余地はない）:

- `aws_cloudwatch_event_rule` の event_pattern に `"AWS API Call via CloudTrail"` を含む変更（CloudTrail→EventBridgeの実配信はLocalStackでは再現されない）
- `aws_iam_role` / `aws_iam_role_policy` / `aws_iam_policy` の新規作成・権限変更（LocalStack Community版はIAM権限を実際には評価・強制しないため、ローカルでは「権限不足で失敗する」ケースを検知できない）
- VPC・Security Group・サブネットなどネットワーク到達性に関わる変更（LocalStackは仮想ネットワークの到達性を厳密にシミュレートしない）
- 他の実サービス連携（Slack実Webhook送信、SNS/SES実配信、外部SaaS API等）の実際の疎通確認が必要な変更

## ステップ5: 判定・打ち切り

- plan/apply成功 かつ `Error:` 無し → **ローカル検証は成功**。`Plan: X to add, Y to change, Z to destroy`（または`No changes`）と主要リソース名を提示
  - 4-2のチェックリストに該当する変更が含まれる場合は、**「ローカル検証は成功したが実環境未確認」であることを明記**し、`tfplan-loop`での実intg環境確認を次のアクションとして提案する（勝手に完了扱いにしない）
  - 差分が意図どおりかの最終判断は人に仰ぐ（成功=無条件OKではない）
- 最大周回数（既定3）到達 → 打ち切り、各周で何を試して何が起きたかをA/B/C/D/E分類つきでまとめて報告

## ステップ6: 後片付け

```bash
terraform destroy -auto-approve   # LocalStack内なので実害なし
cd -
docker compose -f docker/localstack/docker-compose.yml down -v
```

- 検証目的が達成できていれば、ユーザーに断りなく実行してよい（実AWS/共有リソースに影響しないため）
- 継続検証する場合は destroy/down を省略してよい旨をユーザーに確認する

## 報告フォーマット

進行中は1行ずつ:

```
1周目: terraform plan 実行 → Error: Unsupported argument "target" (main.tf:12) [B: 自動修正]
1周目: 修正 → requestParameters.target を正しいキー名に変更
2周目: terraform plan 成功 → Plan: 5 to add, 0 to change, 0 to destroy
2周目: [E] event_pattern が "AWS API Call via CloudTrail" を含む → 実配信はintgで要確認
```

最後に次を提示する:

- 各周の分類（A/B/C/D/E）と対応
- 最終plan差分サマリ
- 人に確認してほしい点（C判定一覧）
- 実環境での確認が必要な点（E判定一覧）と、`tfplan-loop`への引き継ぎ要否

## やらないこと

- 実AWSアカウントへの `apply` / `destroy`（provider設定でLocalStack endpointsに固定されているが、環境変数の消し忘れ等で実AWSに向かう可能性がゼロとは断定しないため、念のため常にprovider設定のendpoints指定を確認してから実行する）
- Slackへの実送信（`slack_webhook_url` はダミー値のまま。実Webhookを設定しての実送信検証はこのスキルの対象外）
- GitLab CIへのpush・ジョブ起動、E判定項目の実環境確認そのもの（それは `tfplan-loop` の役割。このスキルは「Eに該当する」ことを検出し引き継ぐところまで）
- C判定（人に確認が必要）の自動修正
- 3周を超える自動修正
