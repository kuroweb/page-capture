import Foundation
import Observation

@Observable
final class ScanSettingsStore {
    private enum Keys {
        static let outputDirectory = "outputDirectoryPath"
        static let cropRect = "cropRect"
        static let pageTurnDelaySeconds = "pageTurnDelaySeconds"
        static let pageSettleDelaySeconds = "pageSettleDelaySeconds"
        static let endConfirmationsRequired = "endConfirmationsRequired"
        static let pageTurnDirectionMode = "pageTurnDirectionMode"
    }

    var outputDirectory: URL {
        didSet { saveOutputDirectory() }
    }

    var cropRect: CropRect {
        didSet { saveCropRect() }
    }

    /// ページめくりキー送信前の待機（秒）
    var pageTurnDelaySeconds: Double {
        didSet { savePageTurnDelay() }
    }

    /// 画面変化検知後、描画安定まで待つ時間（秒）
    var pageSettleDelaySeconds: Double {
        didSet { savePageSettleDelay() }
    }

    /// 最終ページ判定に必要な連続「未変化」回数
    var endConfirmationsRequired: Int {
        didSet { saveEndConfirmationsRequired() }
    }

    /// ページめくり方向（自動 / 左 / 右）
    var pageTurnDirectionMode: PageTurnDirectionMode {
        didSet { savePageTurnDirectionMode() }
    }

    init() {
        let defaults = UserDefaults.standard
        if let path = defaults.string(forKey: Keys.outputDirectory) {
            outputDirectory = URL(fileURLWithPath: path, isDirectory: true)
        } else {
            outputDirectory = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Documents/page-capture", isDirectory: true)
        }

        if let data = defaults.data(forKey: Keys.cropRect),
           let rect = try? JSONDecoder().decode(CropRect.self, from: data) {
            cropRect = rect
        } else {
            cropRect = .full
        }

        pageTurnDelaySeconds = defaults.object(forKey: Keys.pageTurnDelaySeconds) as? Double ?? 1.0
        pageSettleDelaySeconds = defaults.object(forKey: Keys.pageSettleDelaySeconds) as? Double ?? 0.5
        endConfirmationsRequired = defaults.object(forKey: Keys.endConfirmationsRequired) as? Int ?? 2
        if let raw = defaults.string(forKey: Keys.pageTurnDirectionMode),
           let mode = PageTurnDirectionMode(rawValue: raw) {
            pageTurnDirectionMode = mode
        } else {
            pageTurnDirectionMode = .auto
        }
    }

    private func saveOutputDirectory() {
        UserDefaults.standard.set(outputDirectory.path, forKey: Keys.outputDirectory)
    }

    private func saveCropRect() {
        guard let data = try? JSONEncoder().encode(cropRect) else { return }
        UserDefaults.standard.set(data, forKey: Keys.cropRect)
    }

    private func savePageTurnDelay() {
        UserDefaults.standard.set(pageTurnDelaySeconds, forKey: Keys.pageTurnDelaySeconds)
    }

    private func savePageSettleDelay() {
        UserDefaults.standard.set(pageSettleDelaySeconds, forKey: Keys.pageSettleDelaySeconds)
    }

    private func saveEndConfirmationsRequired() {
        UserDefaults.standard.set(endConfirmationsRequired, forKey: Keys.endConfirmationsRequired)
    }

    private func savePageTurnDirectionMode() {
        UserDefaults.standard.set(pageTurnDirectionMode.rawValue, forKey: Keys.pageTurnDirectionMode)
    }
}
