import CoreGraphics

enum PageDirection: String, Codable {
    case left
    case right

    var keyCode: CGKeyCode {
        switch self {
        case .left: 0x7B
        case .right: 0x7C
        }
    }

    var opposite: PageDirection {
        switch self {
        case .left: .right
        case .right: .left
        }
    }
}

enum PageTurnDirectionMode: String, Codable, CaseIterable, Identifiable {
    case auto
    case left
    case right

    var id: String { rawValue }

    var label: String {
        switch self {
        case .auto:
            "自動"
        case .left:
            "左 (←) 縦書き"
        case .right:
            "右 (→) 横書き"
        }
    }

    var fixedDirection: PageDirection? {
        switch self {
        case .auto: nil
        case .left: .left
        case .right: .right
        }
    }
}
