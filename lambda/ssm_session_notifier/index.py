"""踏み台EC2へのSSM StartSessionをSlackへ通知するLambda。

外部依存を持たず標準ライブラリのみで完結させている(パッケージングを単純化し、
Terraform側は zip 化だけで完結させるため)。

入力イベントは EventBridge 経由の「AWS API Call via CloudTrail」形式を想定:
  detail.eventName            == "StartSession"
  detail.requestParameters.target == 対象の踏み台 instance-id
  detail.responseElements.sessionId
  detail.userIdentity.arn
"""
import json
import os
import urllib.request


def handler(event, context):
    print("received event: %s" % json.dumps(event))

    detail = event.get("detail", {}) or {}
    request_params = detail.get("requestParameters", {}) or {}
    response_elements = detail.get("responseElements", {}) or {}
    user_identity = detail.get("userIdentity", {}) or {}

    target = request_params.get("target", "unknown")
    session_id = response_elements.get("sessionId", "unknown")
    principal = user_identity.get("arn") or user_identity.get("principalId", "unknown")
    event_time = detail.get("eventTime", "unknown")

    message = (
        ":warning: SSM StartSession detected on bastion `%s`\n"
        "- principal: `%s`\n"
        "- sessionId: `%s`\n"
        "- time: `%s`"
    ) % (target, principal, session_id, event_time)

    webhook_url = os.environ.get("SLACK_WEBHOOK_URL")
    if not webhook_url:
        print("SLACK_WEBHOOK_URL is not set; skip notification")
        return {"status": "skipped", "reason": "no webhook url"}

    payload = json.dumps({"text": message}).encode("utf-8")
    req = urllib.request.Request(
        webhook_url,
        data=payload,
        headers={"Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req, timeout=5) as res:
            print("slack response status: %s" % res.status)
    except Exception as exc:  # noqa: BLE001 - Lambdaログに残して再送/アラートに任せる
        print("failed to notify slack: %s" % exc)
        raise

    return {"status": "notified", "target": target, "sessionId": session_id}
