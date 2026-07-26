import AppKit
import CoreGraphics
import Foundation
import ScreenCaptureKit

enum WindowCaptureError: LocalizedError {
    case windowNotFound

    var errorDescription: String? {
        switch self {
        case .windowNotFound:
            "キャプチャ対象のウィンドウが見つかりません。"
        }
    }
}

struct WindowCapture {
    func capture(windowID: CGWindowID) async throws -> CGImage {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let window = content.windows.first(where: { $0.windowID == windowID }) else {
            throw WindowCaptureError.windowNotFound
        }

        let scale = displayScale(for: window)
        let pixelWidth = Int(window.frame.width * scale)
        let pixelHeight = Int(window.frame.height * scale)

        let filter = SCContentFilter(desktopIndependentWindow: window)
        let configuration = SCStreamConfiguration()
        configuration.captureResolution = .best
        configuration.scalesToFit = false
        configuration.width = max(pixelWidth, 1)
        configuration.height = max(pixelHeight, 1)

        return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
    }

    private func displayScale(for window: SCWindow) -> CGFloat {
        let center = CGPoint(x: window.frame.midX, y: window.frame.midY)
        for screen in NSScreen.screens {
            if screen.frame.contains(center) {
                return screen.backingScaleFactor
            }
        }
        return NSScreen.main?.backingScaleFactor ?? 2.0
    }
}

struct ImageCropper {
    func crop(_ image: CGImage, rect: CropRect) -> CGImage? {
        let pixelRect = rect.pixelRect(for: CGSize(width: image.width, height: image.height))
        let integral = CGRect(
            x: floor(pixelRect.origin.x),
            y: floor(pixelRect.origin.y),
            width: floor(pixelRect.width),
            height: floor(pixelRect.height)
        )
        return image.cropping(to: integral)
    }
}

struct ImageDiffer {
    private let sampleSize = 128
    private let gridSize = 8
    /// 画像全体の平均 diff（白地が多いページ向けに従来より敏感）
    private let meanChangeThreshold = 0.008
    /// いずれかのグリッドセルでこの値を超えれば変化とみなす（見出し・目次など局所変化向け）
    private let cellChangeThreshold = 0.035

    func hasChanged(since previous: CGImage, current: CGImage) -> Bool {
        guard let metrics = differenceMetrics(between: previous, and: current) else {
            return true
        }
        return metrics.mean > meanChangeThreshold || metrics.maxCell > cellChangeThreshold
    }

    func isSimilar(since previous: CGImage, current: CGImage) -> Bool {
        !hasChanged(since: previous, current: current)
    }

    func differenceRatio(between a: CGImage, and b: CGImage) -> Double {
        differenceMetrics(between: a, and: b)?.mean ?? 1
    }

    private struct DifferenceMetrics {
        let mean: Double
        let maxCell: Double
    }

    private func differenceMetrics(between a: CGImage, and b: CGImage) -> DifferenceMetrics? {
        guard let left = downsample(a), let right = downsample(b), left.count == right.count else {
            return nil
        }

        let cellPixels = (sampleSize / gridSize) * (sampleSize / gridSize)
        var totalSum = 0.0
        var maxCellDiff = 0.0

        for row in 0..<gridSize {
            for col in 0..<gridSize {
                let startX = col * (sampleSize / gridSize)
                let startY = row * (sampleSize / gridSize)
                var cellSum = 0.0

                for y in startY..<(startY + sampleSize / gridSize) {
                    for x in startX..<(startX + sampleSize / gridSize) {
                        let index = y * sampleSize + x
                        cellSum += abs(Double(left[index]) - Double(right[index])) / 255.0
                    }
                }

                let cellMean = cellSum / Double(cellPixels)
                maxCellDiff = max(maxCellDiff, cellMean)
                totalSum += cellSum
            }
        }

        return DifferenceMetrics(
            mean: totalSum / Double(left.count),
            maxCell: maxCellDiff
        )
    }

    private func downsample(_ image: CGImage) -> [UInt8]? {
        let width = sampleSize
        let height = sampleSize
        var pixels = [UInt8](repeating: 0, count: width * height)

        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else {
            return nil
        }

        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return pixels
    }
}

struct PageTurner {
    func turn(_ direction: PageDirection) {
        let source = CGEventSource(stateID: .combinedSessionState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: direction.keyCode, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: direction.keyCode, keyDown: false)
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }
}
