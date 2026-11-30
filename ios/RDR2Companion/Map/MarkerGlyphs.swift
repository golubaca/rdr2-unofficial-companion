import CoreGraphics
import SwiftUI
import UIKit

/// Pre-tinted SF Symbols for the map canvas, rendered into bitmaps. SwiftUI's
/// Canvas otherwise resolves symbol images as monochrome templates.
@MainActor
enum MarkerGlyphs {
    struct Icon {
        let image: CGImage
        let scale: CGFloat
    }

    private static var cache: [String: Icon] = [:]

    static func image(symbol: String, tint: Color, pointSize: CGFloat, key: String) -> Icon? {
        let cacheKey = "\(symbol)|\(key)|\(Int(pointSize * 10))"
        if let cached = cache[cacheKey] { return cached }

        let configuration = UIImage.SymbolConfiguration(pointSize: pointSize, weight: .semibold)
        guard let base = UIImage(systemName: symbol, withConfiguration: configuration) else {
            return nil
        }
        let tinted = base.withTintColor(UIColor(tint), renderingMode: .alwaysOriginal)
        let renderer = UIGraphicsImageRenderer(size: tinted.size)
        let rendered = renderer.image { _ in
            tinted.draw(in: CGRect(origin: .zero, size: tinted.size))
        }
        guard let cgImage = rendered.cgImage else { return nil }
        let icon = Icon(image: cgImage, scale: rendered.scale)
        cache[cacheKey] = icon
        return icon
    }
}
