# page-capture 設計プラン

macOS 向け Kindle 自動スクリーンショット → PDF 化アプリ。

参考: [FolioBinder（旧 Kindle Scanner）](https://note.com/pikopikopanda/n/nca80ad9ef434)

---

## 1. 目的

正規購入した Kindle 本を、私的使用の範囲内で PDF として手元に残す。Kindle の書籍データやアカウント情報には直接アクセスせず、**画面に表示されている内容をスクリーンショットで記録する**方式とする。

---

## 2. 確定事項

### プロダクト

| # | 項目 | 決定内容 |
|---|------|----------|
| 1 | 利用者・公開範囲 | 個人利用のみ |
| 2 | MVP 機能 | スクショ → 自動ページめくり → 矩形クロップ → PDF 結合、最終ページ自動検知 |
| 3 | ページめくり方向 | 画面 diff で自動切替（まず左、進まなければ右）。`CGEvent` + diff 比較 |
| 4 | キャプチャ対象 | Kindle アプリのウィンドウのみ（ScreenCaptureKit / `CGWindowListCreateImage`） |
| 5 | UI 形態 | シングルウィンドウ（Start / Stop / 進捗 / 設定 / クロッププレビュー） |
| 6 | PDF 出力 | 保存先フォルダ（設定）+ タイムスタンプファイル名 |
| 7 | クロップ設定 | テストキャプチャ 1 枚 + 4 辺ドラッグ調整 |
| 8 | ページめくり後の待機 | 画面変化検知までポーリング、タイムアウト付き |
| 9 | スキャン中の操作 | 独占モード — 開始時に Kindle を前面化、スキャン中は他操作しない |
| 10 | 利用形態 | 手元 Mac または Mac mini + HDMI ダミープラグ |
| 11 | 対応 OS | macOS 15 以降のみ |
| 12 | 開始準備 | 半自動 — Kindle 未起動なら起動、ページ位置はユーザーが先頭に合わせる |
| 13 | 権限 | 初回起動ウィザード（画面収録 + アクセシビリティ） |
| 14 | 停止・失敗時 | 破棄 + 再実行 |
| 15 | 完了 UX | UI 上の完了表示のみ（Finder 表示・Preview 自動起動なし） |
| 16 | 画像形式 | PNG（可逆） |
| 17 | ログ | 失敗時のみファイルログ（`~/Library/Logs/page-capture/`） |
| 18 | 複数 Kindle ウィンドウ | 検出時はエラー（1 冊のみ） |
| 19 | 技術スタック | Swift + SwiftUI + Task（actor なし） |

### 却下・見送り

| 項目 | 理由 |
|------|------|
| **キュー（複数冊順次処理）** | ライブラリから次の本を自動オープンするイメージだったが、Kindle 公開 API がなく Accessibility UI 操作に依存するため非現実的 |
| **actor** | 同時スキャン 1 本 + `Task.cancel()` 前提なら不要。キューも却下のため必要性なし |
| **部分 PDF 保存** | 破棄 + 再実行の方が状態管理が単純 |
| **バックグラウンドキャプチャ** | ページめくりにフォーカスが必要なため困難 |
| **ピクセル値手入力クロップ** | 環境差が大きく実用的でない |

---

## 3. 将来検討（MVP 外）

- **スキャン Resume** — 中間画像保持 + 中断位置から再開（理想）
- **タイトル / 著者 OCR** — ファイル名自動生成
- **ライブラリ自動オープン** — スパイクで Accessibility 操作が通った場合のみ、キュー再検討

---

## 4. 技術アーキテクチャ

```
┌─────────────────────────────────────────┐
│  SwiftUI App (MainActor ViewModel)      │
│  ├─ Setup Wizard (permissions)          │
│  ├─ Crop Editor (test capture + drag)   │
│  └─ Scan Controls (Start / Stop)        │
└──────────────┬──────────────────────────┘
               │ Task { await scanLoop() }
               ▼
┌─────────────────────────────────────────┐
│  Scan Loop (background Task)            │
│  1. Find Kindle window (bundle ID)       │
│  2. Activate window                     │
│  3. Capture → Crop → Append PDF         │
│  4. CGEvent (← or →)                    │
│  5. Wait for diff (timeout)             │
│  6. Repeat until no change → stop       │
└──────────────┬──────────────────────────┘
               │
    ┌──────────┼──────────┐
    ▼          ▼          ▼
ScreenCapture  CGEvent   PDFKit
Kit / CG       (page     (PNG pages)
Window         turn)
```

### 使用 API

| 用途 | API |
|------|-----|
| ウィンドウキャプチャ | ScreenCaptureKit / `CGWindowListCreateImage` |
| ページめくり | `CGEvent`（← / → キー送信） |
| 最終ページ / 描画完了検知 | 連続キャプチャ画像の diff 比較 |
| クロップ | Core Graphics / Core Image |
| PDF 生成 | PDFKit |
| ウィンドウ前面化 | `NSRunningApplication` / Accessibility |
| ログ | `Logger`（OSLog）+ 失敗時ファイル追記 |

### スキャンループ（疑似コード）

```swift
func scanLoop() async throws {
    let window = try findKindleWindow()          // 複数検出時はエラー
    activate(window)

    var direction: PageDirection = .left         // まず左方向
    var lastFrame: CGImage = captureAndCrop(window)

    while !Task.isCancelled {
        sendKey(direction.arrowKey)
        guard let frame = await waitForChange(since: lastFrame, timeout: 3) else {
            if direction == .left {
                direction = .right                 // 左で進まなければ右へ
                continue
            }
            break                                  // 両方向ダメ → 最終ページ
        }
        appendToPDF(frame)
        lastFrame = frame
    }
    finalizePDF()
}
```

---

## 5. UI 構成

### メイン画面

- **Start / Stop** ボタン
- **進捗表示** — 現在ページ数
- **状態表示** — Kindle 検出 / スキャン中 / 完了 / エラー
- Kindle 未検出・複数ウィンドウ検出時は Start 無効

### 設定

- PDF 保存先フォルダ
- クロップ範囲（テストキャプチャ + 4 辺ドラッグ）

### 初回起動ウィザード

- 画面収録権限チェック → System Settings への導線
- アクセシビリティ権限チェック → System Settings への導線
- 許可後の再起動案内

---

## 6. 利用フロー

1. macOS 版 Kindle で対象の本を開き、表紙（先頭ページ）を表示
2. page-capture を起動（初回は権限ウィザード）
3. テストキャプチャでクロップ範囲を調整（初回 or ディスプレイ変更時）
4. Start → Kindle が前面化され、独占モードでスキャン開始
5. 最終ページ検知で自動停止 → PDF 保存 → UI に完了表示

### Mac mini 専用機

- HDMI ダミープラグ接続
- Kindle ログイン済み、本を表紙表示
- スキャン中は他操作しない

---

## 7. 実装フェーズ

| Phase | 内容 | 完了条件 |
|-------|------|----------|
| **1** | Xcode プロジェクト作成、権限ウィザード、Kindle ウィンドウ検出 | Kindle ウィンドウを検出し、権限状態を表示できる |
| **2** | ウィンドウキャプチャ、テストキャプチャ、クロップ UI（4 辺ドラッグ） | テスト画像をクロップしてプレビュー表示できる |
| **3** | ページめくり（`CGEvent`）、diff 待機、方向自動切替、最終ページ検知 | 数ページを自動めくりして停止できる |
| **4** | PDF 生成、保存先設定、失敗時ファイルログ | 1 冊分を PDF として保存できる |
| **5** | Mac mini + ダミープラグでの実機確認 | 長時間スキャンが安定動作 |

---

## 8. エッジケースと対応

| ケース | 対応 |
|--------|------|
| Kindle 未起動 | 自動起動 |
| Kindle ウィンドウ複数 | エラー表示、Start 無効 |
| ページめくり後タイムアウト | ログ記録、スキャン中断（破棄） |
| Stop ボタン | `Task.cancel()` → 中間データ破棄 |
| ディスプレイ環境変更 | テストキャプチャでクロップ再設定 |
| スキャン中に他アプリ操作 | 非推奨（独占モード）。結果は不定 |

---

## 9. プロジェクト構成（案）

```
page-capture/
├── plans/
│   └── concept.md
├── README.md
└── PageCapture/
    ├── PageCaptureApp.swift
    ├── Views/
    │   ├── MainView.swift
    │   ├── CropEditorView.swift
    │   └── SetupWizardView.swift
    ├── ViewModels/
    │   └── ScanViewModel.swift
    ├── Services/
    │   ├── KindleWindowFinder.swift
    │   ├── WindowCapture.swift
    │   ├── PageTurner.swift
    │   ├── ImageDiffer.swift
    │   ├── ImageCropper.swift
    │   ├── PDFBuilder.swift
    │   ├── PermissionChecker.swift
    │   └── FileLogger.swift
    └── Models/
        ├── CropRect.swift
        ├── ScanSettings.swift
        └── PageDirection.swift
```

---

## 10. 注意事項

- 私的使用目的での複製（著作権法第 30 条第 1 項）の範囲内での利用を想定
- 生成 PDF の共有・商用利用は著作権侵害となる可能性がある
- DRM 回避ではなく、スクリーンショット操作の自動化である
