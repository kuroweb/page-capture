# page-capture

macOS 版 Kindle アプリの画面を自動スクリーンショットし、PDF にまとめる Swift アプリ（個人利用）。

## ステータス

設計フェーズ。実装は未着手。

## 要件

- macOS 15 以降
- macOS 版 Kindle アプリ

## ドキュメント

- [plans/concept.md](plans/concept.md) — 設計プラン・確定事項・アーキテクチャ

## リポジトリ構成

```
page-capture/
├── AGENTS.md              # エージェント設定（正本）
├── CLAUDE.md              # @AGENTS.md のインポート
├── plans/
│   └── concept.md
├── .agents/skills/        # スキル正本
└── .claude/skills/        # → .agents/skills への symlink
```

## 注意

私的使用目的での利用を想定。生成した PDF の共有・商用利用は行わないこと。
