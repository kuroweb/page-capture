import CoreGraphics
import SwiftUI
import AppKit

struct CropEditorView: View {
    @Environment(ScanSettingsStore.self) private var settings
    @Bindable var viewModel: ScanViewModel

    @State private var testImage: CGImage?
    @State private var errorMessage: String?
    @State private var dragRect = CropRect(top: 0.08, left: 0.02, bottom: 0.05, right: 0.02)
    @State private var isCapturing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("クロップ設定")
                .font(.headline)

            HStack {
                Button(isCapturing ? "キャプチャ中…" : "テストキャプチャ") {
                    captureTest()
                }
                .disabled(viewModel.isScanning || isCapturing)

                if testImage != nil {
                    Button("保存") {
                        settings.cropRect = dragRect
                    }
                }

                Spacer()

                if let testImage {
                    Text("\(testImage.width) × \(testImage.height) px")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
                    .font(.caption)
            }

            Group {
                if let testImage {
                    CropOverlayView(image: testImage, cropRect: $dragRect)
                        .id("\(testImage.width)x\(testImage.height)")
                } else {
                    ContentUnavailableView(
                        "プレビューなし",
                        systemImage: "crop",
                        description: Text("テストキャプチャで Kindle ウィンドウを取得してください。")
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 8))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func captureTest() {
        errorMessage = nil
        isCapturing = true
        Task {
            defer { isCapturing = false }
            do {
                let image = try await viewModel.captureTestImage()
                testImage = image
                dragRect = settings.cropRect == .full
                    ? CropRect(top: 0.08, left: 0.02, bottom: 0.05, right: 0.02)
                    : settings.cropRect
            } catch {
                testImage = nil
                errorMessage = error.localizedDescription
            }
        }
    }
}

private struct CropOverlayView: View {
    let image: CGImage
    @Binding var cropRect: CropRect

    @State private var dragStartRect: CropRect?

    private var imageAspectRatio: CGFloat {
        CGFloat(image.width) / CGFloat(image.height)
    }

    private var displayScale: CGFloat {
        NSScreen.main?.backingScaleFactor ?? 2.0
    }

    private enum Handle {
        case top, bottom, left, right
    }

    var body: some View {
        GeometryReader { geometry in
            let displayRect = aspectFitRect(aspectRatio: imageAspectRatio, in: geometry.size)

            ZStack {
                Image(decorative: image, scale: displayScale)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: displayRect.width, height: displayRect.height)
                    .position(x: displayRect.midX, y: displayRect.midY)

                if displayRect.width > 10, displayRect.height > 10 {
                    cropRectangle(in: displayRect)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }

    @ViewBuilder
    private func cropRectangle(in displayRect: CGRect) -> some View {
        let crop = cropRect.pixelRect(for: displayRect.size)
        let offsetRect = crop.offsetBy(dx: displayRect.minX, dy: displayRect.minY)

        ZStack {
            Path { path in
                path.addRect(displayRect)
                path.addRect(offsetRect)
            }
            .fill(.black.opacity(0.45), style: FillStyle(eoFill: true))

            Rectangle()
                .stroke(.yellow, lineWidth: 2)
                .frame(width: offsetRect.width, height: offsetRect.height)
                .position(x: offsetRect.midX, y: offsetRect.midY)

            handle(at: CGPoint(x: offsetRect.midX, y: offsetRect.minY), handle: .top, displayRect: displayRect)
            handle(at: CGPoint(x: offsetRect.midX, y: offsetRect.maxY), handle: .bottom, displayRect: displayRect)
            handle(at: CGPoint(x: offsetRect.minX, y: offsetRect.midY), handle: .left, displayRect: displayRect)
            handle(at: CGPoint(x: offsetRect.maxX, y: offsetRect.midY), handle: .right, displayRect: displayRect)
        }
    }

    private func handle(at point: CGPoint, handle: Handle, displayRect: CGRect) -> some View {
        Circle()
            .fill(.yellow)
            .frame(width: 18, height: 18)
            .position(point)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if dragStartRect == nil {
                            dragStartRect = cropRect
                        }
                        guard let start = dragStartRect else { return }
                        updateCrop(handle: handle, start: start, translation: value.translation, displayRect: displayRect)
                    }
                    .onEnded { _ in
                        dragStartRect = nil
                    }
            )
    }

    private func updateCrop(handle: Handle, start: CropRect, translation: CGSize, displayRect: CGRect) {
        guard displayRect.width > 0, displayRect.height > 0 else { return }

        var next = start
        switch handle {
        case .top:
            next.top = clamp(start.top + translation.height / displayRect.height, min: 0, max: 1 - start.bottom - 0.1)
        case .bottom:
            next.bottom = clamp(start.bottom - translation.height / displayRect.height, min: 0, max: 1 - start.top - 0.1)
        case .left:
            next.left = clamp(start.left + translation.width / displayRect.width, min: 0, max: 1 - start.right - 0.1)
        case .right:
            next.right = clamp(start.right - translation.width / displayRect.width, min: 0, max: 1 - start.left - 0.1)
        }
        cropRect = next
    }

    private func clamp(_ value: CGFloat, min: CGFloat, max: CGFloat) -> CGFloat {
        Swift.min(Swift.max(value, min), max)
    }

    private func aspectFitRect(aspectRatio: CGFloat, in container: CGSize) -> CGRect {
        guard aspectRatio > 0, container.width > 0, container.height > 0 else {
            return .zero
        }

        let containerAspect = container.width / container.height
        let width: CGFloat
        let height: CGFloat

        if containerAspect > aspectRatio {
            height = container.height
            width = height * aspectRatio
        } else {
            width = container.width
            height = width / aspectRatio
        }

        let x = (container.width - width) / 2
        let y = (container.height - height) / 2
        return CGRect(x: x, y: y, width: width, height: height)
    }
}
