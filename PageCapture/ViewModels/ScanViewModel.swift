import CoreGraphics
import Foundation
import Observation

enum ScanPhase: Equatable {
    case idle
    case scanning
    case completed(outputPath: String)
    case failed(message: String)
}

enum KindleStatus: Equatable {
    case unknown
    case notRunning
    case notFound
    case multiple(count: Int)
    case ready(title: String?)

    var label: String {
        switch self {
        case .unknown:
            "確認中…"
        case .notRunning:
            "Kindle 未起動"
        case .notFound:
            "ウィンドウ未検出"
        case .multiple(let count):
            "ウィンドウ \(count) 個（1 冊のみ可）"
        case .ready(let title):
            if let title, !title.isEmpty {
                "準備完了: \(title)"
            } else {
                "準備完了"
            }
        }
    }
}

private enum PageAdvanceResult {
    case advanced(CGImage)
    case unchanged
}

@Observable
@MainActor
final class ScanViewModel {
    var phase: ScanPhase = .idle
    var pageCount = 0
    var kindleStatus: KindleStatus = .unknown
    var statusMessage = ""

    private var scanTask: Task<Void, Never>?
    private let windowFinder = KindleWindowFinder()
    private let windowCapture = WindowCapture()
    private let imageCropper = ImageCropper()
    private let imageDiffer = ImageDiffer()
    private let pageTurner = PageTurner()

    var isScanning: Bool {
        if case .scanning = phase { return true }
        return false
    }

    var canStart: Bool {
        if isScanning { return false }
        if case .ready = kindleStatus { return true }
        return false
    }

    func refreshKindleStatus() {
        if !windowFinder.isKindleRunning() {
            kindleStatus = .notRunning
            return
        }

        let windows = windowFinder.findWindows()
        switch windows.count {
        case 0:
            kindleStatus = .notFound
        case 1:
            kindleStatus = .ready(title: windows[0].title)
        default:
            kindleStatus = .multiple(count: windows.count)
        }
    }

    func prepareKindle() {
        windowFinder.launchKindleIfNeeded()
        Task {
            try? await Task.sleep(for: .seconds(2))
            refreshKindleStatus()
        }
    }

    func startScan(settings: ScanSettingsStore) {
        guard canStart else { return }

        scanTask?.cancel()
        phase = .scanning
        pageCount = 0
        statusMessage = "スキャン開始"

        scanTask = Task {
            do {
                try await runScan(settings: settings)
            } catch is CancellationError {
                phase = .idle
                statusMessage = "停止しました"
            } catch {
                FileLogger.logError(error.localizedDescription)
                phase = .failed(message: error.localizedDescription)
                statusMessage = error.localizedDescription
            }
        }
    }

    func stopScan() {
        scanTask?.cancel()
        scanTask = nil
        phase = .idle
        statusMessage = "停止しました"
    }

    func captureTestImage() async throws -> CGImage {
        let window = try windowFinder.resolveSingleWindow()
        windowFinder.activate(window: window)
        try await Task.sleep(for: .milliseconds(400))
        return try await windowCapture.capture(windowID: window.windowID)
    }

    private func runScan(settings: ScanSettingsStore) async throws {
        windowFinder.launchKindleIfNeeded()
        try await Task.sleep(for: .milliseconds(500))

        let window = try windowFinder.resolveSingleWindow()
        windowFinder.activate(window: window)

        var pdfBuilder = PDFBuilder()
        var readingDirection = settings.pageTurnDirectionMode.fixedDirection
        var probeDirection = PageDirection.left
        var unchangedStreak = 0

        guard var lastFrame = await captureFrame(windowID: window.windowID, cropRect: settings.cropRect) else {
            throw ScanError.captureFailed
        }

        pdfBuilder.appendPage(lastFrame)
        pageCount = 1
        statusMessage = "ページ \(pageCount)"

        scanLoop: while !Task.isCancelled {
            try await Task.sleep(for: .seconds(settings.pageTurnDelaySeconds))

            let direction = readingDirection ?? probeDirection
            let result = await attemptPageTurn(
                windowID: window.windowID,
                cropRect: settings.cropRect,
                direction: direction,
                since: lastFrame,
                settleDelay: settings.pageSettleDelaySeconds
            )

            switch result {
            case .advanced(let frame):
                unchangedStreak = 0
                readingDirection = direction
                pdfBuilder.appendPage(frame)
                lastFrame = frame
                pageCount += 1
                statusMessage = "ページ \(pageCount)"

            case .unchanged:
                if readingDirection == nil {
                    guard probeDirection == .left else {
                        break scanLoop
                    }
                    probeDirection = .right
                    statusMessage = "めくり方向を切り替え…"
                    continue scanLoop
                }

                unchangedStreak += 1
                statusMessage = "最終ページ確認 \(unchangedStreak)/\(settings.endConfirmationsRequired)"

                if unchangedStreak >= settings.endConfirmationsRequired {
                    break scanLoop
                }
            }
        }

        try Task.checkCancellation()

        let outputURL = makeOutputURL(directory: settings.outputDirectory)
        try pdfBuilder.write(to: outputURL)

        phase = .completed(outputPath: outputURL.path)
        statusMessage = "完了: \(outputURL.lastPathComponent)（\(pageCount) ページ）"
        refreshKindleStatus()
    }

    private func attemptPageTurn(
        windowID: CGWindowID,
        cropRect: CropRect,
        direction: PageDirection,
        since previous: CGImage,
        settleDelay: Double
    ) async -> PageAdvanceResult {
        pageTurner.turn(direction)

        if let frame = await waitForPageChange(
            windowID: windowID,
            cropRect: cropRect,
            since: previous,
            settleDelay: settleDelay,
            timeout: 5
        ) {
            return .advanced(frame)
        }

        try? await Task.sleep(for: .seconds(settleDelay))
        guard let current = await captureFrame(windowID: windowID, cropRect: cropRect) else {
            return .unchanged
        }

        if imageDiffer.isSimilar(since: previous, current: current) {
            return .unchanged
        }

        return .advanced(current)
    }

    private func captureFrame(windowID: CGWindowID, cropRect: CropRect) async -> CGImage? {
        guard let captured = try? await windowCapture.capture(windowID: windowID) else { return nil }
        return imageCropper.crop(captured, rect: cropRect)
    }

    private func waitForPageChange(
        windowID: CGWindowID,
        cropRect: CropRect,
        since previous: CGImage,
        settleDelay: Double,
        timeout: TimeInterval
    ) async -> CGImage? {
        let deadline = Date().addingTimeInterval(timeout)

        while Date() < deadline {
            try? await Task.sleep(for: .milliseconds(150))
            if Task.isCancelled { return nil }

            guard let current = await captureFrame(windowID: windowID, cropRect: cropRect) else {
                continue
            }

            if imageDiffer.hasChanged(since: previous, current: current) {
                try? await Task.sleep(for: .seconds(settleDelay))
                if Task.isCancelled { return nil }
                return await captureFrame(windowID: windowID, cropRect: cropRect) ?? current
            }
        }

        return nil
    }

    private func makeOutputURL(directory: URL) -> URL {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let name = "\(formatter.string(from: Date())).pdf"
        return directory.appendingPathComponent(name)
    }
}

enum ScanError: LocalizedError {
    case captureFailed

    var errorDescription: String? {
        switch self {
        case .captureFailed:
            "スクリーンショットの取得に失敗しました。"
        }
    }
}
