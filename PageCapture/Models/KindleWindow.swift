import CoreGraphics
import Foundation

struct KindleWindow: Identifiable, Equatable {
    let windowID: CGWindowID
    let title: String?
    let bounds: CGRect

    var id: CGWindowID { windowID }
}

enum KindleWindowError: LocalizedError {
    case notRunning
    case notFound
    case multipleFound(count: Int)

    var errorDescription: String? {
        switch self {
        case .notRunning:
            "Kindle アプリが起動していません。"
        case .notFound:
            "Kindle ウィンドウが見つかりません。本を開いてください。"
        case .multipleFound(let count):
            "Kindle ウィンドウが \(count) 個見つかりました。1 冊だけ開いてください。"
        }
    }
}
