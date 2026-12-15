import AppKit
import MapKit

/// Keep the map and its overlays in one backing layer. Panning changes only its origin.
final class RouteSnapshotCanvas: CALayer {
    var drawMap: ((NSRect) -> Void)?

    override func action(forKey event: String) -> CAAction? { nil }

    /// An earlier request may now expose more empty space if the drag reversed direction.
    func canReplace(with next: NSRect, in visibleBounds: NSRect) -> Bool {
        func coverage(_ rect: NSRect) -> CGFloat {
            let visible = rect.intersection(visibleBounds)
            return visible.width * visible.height
        }
        return coverage(next) >= coverage(frame)
    }

    override func draw(in context: CGContext) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        drawMap?(bounds)
    }
}

enum RouteSnapshotDrawing {
    static func draw(_ summary: RouteSummary, projection: AppleMapProjection, viewport: MKMapRect, in bounds: NSRect,
                     trace: TraceStroke, cursor: RouteCoordinate? = nil) {
        func position(_ coordinate: RouteCoordinate) -> NSPoint? {
            let location = CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude)
            guard let point = projection.point(for: location, viewport: viewport) else { return nil }
            return NSPoint(x: bounds.minX + point.x * bounds.width, y: bounds.minY + point.y * bounds.height)
        }
        for segment in summary.segments where segment.count > 1 {
            let path = NSBezierPath()
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            var connected = false
            for coordinate in segment {
                guard let point = position(coordinate) else { connected = false; continue }
                if connected { path.line(to: point) } else { path.move(to: point) }
                connected = true
            }
            NSColor.white.setStroke()
            path.lineWidth = trace.outline
            path.stroke()
            trace.color.setStroke()
            path.lineWidth = trace.width
            path.stroke()
        }
        if let point = summary.start.flatMap(position) { marker(at: point, title: "S", color: .systemGreen) }
        if summary.pointCount > 1, let point = summary.end.flatMap(position) {
            marker(at: point, title: "F", color: .systemRed)
        }
        for placemark in summary.placemarks {
            guard let point = position(placemark.coordinate) else { continue }
            guard bounds.insetBy(dx: -8, dy: -8).contains(point) else { continue }
            placemarkLabel(placemark.name, at: point)
        }
        if let point = cursor.flatMap(position) {
            let dot = NSBezierPath(ovalIn: NSRect(x: point.x - 5, y: point.y - 5, width: 10, height: 10))
            NSColor.systemOrange.setFill()
            dot.fill()
            NSColor.white.setStroke()
            dot.lineWidth = 2
            dot.stroke()
        }
    }

    private static func placemarkLabel(_ title: String, at point: NSPoint) {
        let dot = NSBezierPath(ovalIn: NSRect(x: point.x - 5, y: point.y - 5, width: 10, height: 10))
        NSColor.systemPurple.setFill()
        dot.fill()
        NSColor.white.setStroke()
        dot.lineWidth = 1.5
        dot.stroke()
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: NSColor.labelColor,
            .backgroundColor: NSColor.textBackgroundColor,
        ]
        (title as NSString).draw(at: NSPoint(x: point.x + 8, y: point.y - 7), withAttributes: attributes)
    }

    private static func marker(at point: NSPoint, title: String, color: NSColor) {
        let circle = NSBezierPath(ovalIn: NSRect(x: point.x - 10, y: point.y - 10, width: 20, height: 20))
        color.setFill()
        circle.fill()
        NSColor.white.setStroke()
        circle.lineWidth = 2
        circle.stroke()
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 11, weight: .bold), .foregroundColor: NSColor.white]
        let size = (title as NSString).size(withAttributes: attributes)
        (title as NSString).draw(at: NSPoint(x: point.x - size.width / 2, y: point.y - size.height / 2), withAttributes: attributes)
    }
}
