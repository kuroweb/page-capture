import CoreGraphics

struct CropRect: Codable, Equatable {
    var top: CGFloat
    var left: CGFloat
    var bottom: CGFloat
    var right: CGFloat

    static let full = CropRect(top: 0, left: 0, bottom: 0, right: 0)

    func pixelRect(for size: CGSize) -> CGRect {
        let width = size.width * (1 - left - right)
        let height = size.height * (1 - top - bottom)
        return CGRect(
            x: size.width * left,
            y: size.height * top,
            width: max(width, 1),
            height: max(height, 1)
        )
    }
}
