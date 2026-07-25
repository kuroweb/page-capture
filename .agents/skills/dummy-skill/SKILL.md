---
name: dummy-skill
description: |
  プレースホルダースキル。スキル追加時の雛形として参照する。
  「dummy skill」「ダミースキル」等のリクエスト時、またはスキル構成の確認時に使う。
---

# dummy-skill

このスキルは `.agents/skills/` 整備用のプレースホルダーです。実際のワークフローは未定義です。

## 使い方

1. `.agents/skills/dummy-skill/` をコピーして新しいスキル名のディレクトリを作る
2. `SKILL.md` の frontmatter（`name`, `description`）と本文を書き換える
3. 変更は `.agents/skills/` のみ行う（`.claude/skills` は symlink）

## 新規スキル追加チェックリスト

- [ ] `name` は kebab-case、64 文字以内
- [ ] `description` に WHAT（何をするか）と WHEN（いつ使うか）を含める
- [ ] 本文は 500 行以内を目安に簡潔に書く
