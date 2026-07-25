import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct PDFBuilder {
    private var pages: [CGImage] = []

    var pageCount: Int {
        pages.count
    }

    mutating func appendPage(_ image: CGImage) {
        pages.append(image)
    }

    func write(to url: URL) throws {
        guard !pages.isEmpty else {
            throw PDFBuilderError.writeFailed
        }

        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        guard let destination = CGImageDestinationCreateWithURL(
            url as CFURL,
            UTType.pdf.identifier as CFString,
            pages.count,
            nil
        ) else {
            throw PDFBuilderError.writeFailed
        }

        for image in pages {
            CGImageDestinationAddImage(destination, image, nil)
        }

        guard CGImageDestinationFinalize(destination) else {
            throw PDFBuilderError.writeFailed
        }
    }
}

enum PDFBuilderError: LocalizedError {
    case writeFailed

    var errorDescription: String? {
        switch self {
        case .writeFailed:
            "PDF の書き込みに失敗しました。"
        }
    }
}
