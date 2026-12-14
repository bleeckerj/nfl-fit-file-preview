import AppKit

enum FrameError: LocalizedError {
    case loading, changed, encoding, invalidDestination

    var errorDescription: String? {
        switch self {
        case .loading: return "The view is still loading or unavailable. Check the map and try again."
        case .changed: return "The view changed. Please save again."
        case .encoding: return "Couldn’t render the PNG."
        case .invalidDestination: return "Choose a new PNG file and leave the route file unchanged."
        }
    }
}

enum FrameDrawing {
    static func png(_ frame: RouteFrame, map: NSImage) throws -> Data {
        let size = frame.outputSize
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: bitmap) else { throw FrameError.encoding }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        map.draw(in: NSRect(origin: NSPoint(x: 0, y: frame.footerHeight), size: frame.viewSize))
        footer(frame, in: NSRect(x: 0, y: 0, width: size.width, height: frame.footerHeight))
        context.flushGraphics()
        guard let data = bitmap.representation(using: .png, properties: [:]) else { throw FrameError.encoding }
        return data
    }

    private static let gray = NSColor(srgbRed: 0.68, green: 0.74, blue: 0.78, alpha: 1)

    static func footer(_ frame: RouteFrame, in rect: NSRect) {
        guard rect.width > 0, rect.height > 0 else { return }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSBezierPath(rect: rect).addClip()
        NSColor(srgbRed: 0.063, green: 0.086, blue: 0.106, alpha: 1).setFill()
        rect.fill()
        let transform = NSAffineTransform()
        transform.translateX(by: rect.minX, yBy: rect.maxY)
        let scale = rect.width / 1200
        transform.scale(by: scale)
        transform.concat()
        let creditTop = rect.height / scale - 32
        var y: CGFloat = 12
        if frame.hasTitle {
            if frame.fields.contains(.name) {
                text(frame.value(.name), 36, y, frame.fields.contains(.date) ? 810 : 1128, 38)
            }
            if frame.fields.contains(.date) {
                let right = frame.fields.contains(.name)
                text(frame.value(.date), right ? 862 : 36, y + 9, 302, 25, gray, right)
            }
            y += 56
        }
        let stats = frame.stats
        for (index, field) in stats.enumerated() {
            let width = (frame.beside ? 656 : 1128) / CGFloat(stats.count)
            let x = 36 + CGFloat(index) * width
            text(field == .elapsed ? "ELAPSED" : field.rawValue.uppercased(), x, y + 4, width - 10, 18, gray)
            text(frame.value(field), x, y + 28, width - 10, frame.beside ? 32 : 36, .white, false, shrink: true)
        }
        if frame.fields.contains(.graph) {
            let top = y + (frame.beside ? 5 : stats.isEmpty ? 10 : 94)
            let bottom = creditTop - 20
            let left: CGFloat = frame.beside ? 715 : 36
            profile(frame, NSRect(x: left, y: -bottom, width: 1164 - left, height: bottom - top))
        }
        text("FIT File Preview", 36, creditTop, 1128, 22, gray, true)
    }

    private static func text(_ value: String?, _ x: CGFloat, _ top: CGFloat, _ width: CGFloat, _ size: CGFloat,
                             _ color: NSColor = .white, _ right: Bool = false, shrink: Bool = false) {
        guard let value else { return }
        let string = value as NSString
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        style.alignment = right ? .right : .left
        let font = NSFont.systemFont(ofSize: size, weight: .semibold)
        let length = string.size(withAttributes: [.font: font]).width
        let fitted = shrink && length > width ? max(14, size * (width - 2) / length) : size
        string.draw(in: NSRect(x: x, y: -top - size * 1.4, width: width, height: size * 1.4),
                    withAttributes: [.font: NSFont.systemFont(ofSize: fitted, weight: .semibold),
                                     .foregroundColor: color, .paragraphStyle: style])
    }

    private static func profile(_ frame: RouteFrame, _ box: NSRect) {
        let data = frame.summary.metadata.elevation
        let segments = data.segments.filter { $0.count > 1 }
        let points = segments.joined()
        guard let low = points.lazy.map(\.elevationMeters).min(), let high = points.lazy.map(\.elevationMeters).max() else { return }
        let span = box.width - 128
        for (y, value) in [(box.maxY, high), (box.minY, low)] {
            gray.withAlphaComponent(0.35).setFill()
            NSRect(x: box.minX, y: y, width: span, height: 1.5).fill()
            text(frame.altitude(value), box.maxX - 122, -y - 11, 122, 18, gray, true, shrink: true)
        }
        let cyan = NSColor(srgbRed: 0.325, green: 0.878, blue: 1, alpha: 1)
        for segment in segments {
            let line = NSBezierPath()
            var first: CGFloat = 0
            for p in ElevationChartGeometry.reduced(segment, distance: data.distanceMeters, columns: Int(span * 2)) {
                let x = box.minX + span * p.distanceMeters / max(1, data.distanceMeters)
                let level = high > low ? (p.elevationMeters - low) / (high - low) : 0.5
                let point = NSPoint(x: x, y: box.minY + level * box.height)
                if line.isEmpty { line.move(to: point); first = x } else { line.line(to: point) }
            }
            line.lineWidth = 3
            line.lineJoinStyle = .round
            cyan.setStroke()
            line.stroke()
            line.line(to: NSPoint(x: line.currentPoint.x, y: box.minY))
            line.line(to: NSPoint(x: first, y: box.minY))
            line.close()
            cyan.withAlphaComponent(0.2).setFill()
            line.fill()
        }
    }
}
