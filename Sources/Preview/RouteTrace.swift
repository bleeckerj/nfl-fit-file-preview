import AppKit

struct RouteTrace: Equatable {
    var width: Double?
    var color: NSColor?

    func stroke(for style: RouteMapStyle, terrain: Bool = false) -> TraceStroke {
        let defaultColor: NSColor
        switch style {
        case .apple: defaultColor = .systemBlue
        case .relief: defaultColor = terrain ? .init(rgb: 0x53e0ff) : .init(rgb: 0x40d9ff)
        case .blackbird: defaultColor = .init(rgb: 0xc8ff00)
        case .satellite: defaultColor = .init(rgb: 0xffdf00)
        }
        let width = width ?? (terrain ? 2.8 : 4)
        let border = terrain ? min(width * 2.2 / 2.8, 2.2) : min(width * 0.75, 3)
        return TraceStroke(width: width, outline: width + border, color: color ?? defaultColor)
    }
}

struct TraceStroke {
    let width: Double
    let outline: Double
    let color: NSColor

    var webValue: [String: Any] {
        let rgb = color.usingColorSpace(.sRGB) ?? .black
        let components = [rgb.redComponent, rgb.greenComponent, rgb.blueComponent]
        let hex = components.map { String(format: "%02x", Int(($0 * 255).rounded())) }.joined()
        return ["width": width, "outline": outline, "color": "#" + hex]
    }
}

private extension NSColor {
    convenience init(rgb: Int) {
        self.init(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                  blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
}
