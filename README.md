# page-capture

- macOS 版 Kindle アプリの画面を自動スクリーンショットし、PDF にまとめる Swift アプリ（個人利用）。
- Kindle の書籍データには触れず、表示されているウィンドウを ScreenCaptureKit でキャプチャする。

## 要件

- macOS 15 以降
- macOS 版 Kindle アプリ
- ソースからビルドする場合は Xcode（Command Line Tools のみでは不可）

## アプリの使い方

### 起動

- 同梱のビルド済みアプリを開く

  ```bash
  open dist/PageCapture.app
  ```

- 初回起動で Gatekeeper に止められた場合は、Finder で `dist/PageCapture.app` を右クリック →「開く」
- 初回起動時に **画面収録** と **アクセシビリティ** の許可が必要。セットアップウィザードから設定でき、付与後は再起動が必要な場合がある

### スキャン

1. Kindle で本を開き、先頭ページを表示する（Kindle ウィンドウは 1 つだけ）
2. page-capture を起動し、権限ウィザードを完了
3. 「テストキャプチャ」でプレビューを確認し、4 辺ドラッグでクロップ範囲を調整して「保存」
4. 必要なら設定（ページめくり方向・間隔など）を調整
5. Start → 自動スキャン → 完了後、PDF が保存先フォルダに出力される

#### 注意事項

- スキャン中は Kindle を前面に保ち、マウス・キーボード操作は避ける
- Stop で中断可能（中断時は PDF は保存されない）

### 設定

| 項目 | 説明 | デフォルト |
|------|------|-----------|
| 保存先 | PDF の出力フォルダ | `~/Documents/page-capture/` |
| ページめくり方向 | 自動 / 左 (←) 縦書き / 右 (→) 横書き | 自動 |
| ページめくり間隔 | キー送信までの待機（秒） | 1.0 |
| 描画安定待機 | 画面変化検知後の待機（秒） | 0.5 |
| 最終ページ確認 | 連続「未変化」で終了とみなす回数 | 2 |

- PDF ファイル名は `yyyyMMdd-HHmmss.pdf` 形式
- エラー時は `~/Library/Logs/page-capture/error.log` に記録

## 開発フロー

### ビルド（開発）

- プロジェクトを開いて Run

  ```bash
  open PageCapture.xcodeproj
  ```

- Xcode で `PageCapture` スキームを Run

### dist 更新

- ソース変更後、`dist/PageCapture.app` を Release ビルドで更新する

  ```bash
  xcodebuild -project PageCapture.xcodeproj -scheme PageCapture -configuration Release -derivedDataPath build/DerivedData build
  rm -rf dist/PageCapture.app
  mkdir -p dist
  cp -R build/DerivedData/Build/Products/Release/PageCapture.app dist/
  ```

## 注意

- 私的使用目的での利用を想定。生成した PDF の共有・商用利用は行わないこと。
