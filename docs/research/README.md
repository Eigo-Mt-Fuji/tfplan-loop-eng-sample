# docs/research/

`researcher`ロール（`.claude/agents/researcher.md`）はファイル書き込み権限を持たないため、調査結果は
最終レポートのテキストとしてのみ返す。ここに残す必要がある調査結果は、呼び出し元
（Write権限を持つオーケストレーター側）が本ディレクトリにファイルとして保存する。

設計の背景は `docs/design/agent-role-separation.md` を参照。
