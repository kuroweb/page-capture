# AGENTS.md

## エージェント設定

### Rules

- 正本は本ファイル（`AGENTS.md`）。`CLAUDE.md` は `@AGENTS.md` のインポートのみとし、他ツール向けの Rules 生成物は置かない。
- 変更は `AGENTS.md` を直接編集する。

### Skills

- 正本は `.agents/skills/`（`.agents/skills/<skill-name>/SKILL.md`）。変更はここを直接編集する。
- `.claude/skills` は `.agents/skills` への symlink とし、実体や別コピーは置かない。
