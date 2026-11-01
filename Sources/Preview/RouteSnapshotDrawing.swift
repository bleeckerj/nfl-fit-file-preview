import AppKit
import MapKit

enum RouteSnapshotDrawing {
    static func draw(_ snapshot: MKMapSnapshotter.Snapshot, summary: RouteSummary, in bounds: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSBezierPath(rect: bounds).addClip()
        snapshot.image.draw(in: bounds)
        let transform = AffineTransform(scaleByX: bounds.width / snapshot.image.size.width,
                                        byY: bounds.height / snapshot.image.size.height)
        for segment in summary.segments where segment.count > 1 {
            let path = NSBezierPath()
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            for (index, coordinate) in segment.enumerated() {
                let point = transform.transform(snapshot.point(for: CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude)))
                if index == 0 { path.move(to: point) } else { path.line(to: point) }
            }
            NSColor.white.setStroke()
            path.lineWidth = 7
            path.stroke()
            NSColor.systemBlue.setStroke()
            path.lineWidth = 4
            path.stroke()
        }
        if let start = summary.start { marker(start, title: "S", color: .systemGreen, snapshot: snapshot, transform: transform) }
        if let end = summary.end, summary.pointCount > 1 { marker(end, title: "F", color: .systemRed, snapshot: snapshot, transform: transform) }
    }

    private static func marker(_ coordinate: RouteCoordinate, title: String, color: NSColor,
                               snapshot: MKMapSnapshotter.Snapshot, transform: AffineTransform) {
        let point = transform.transform(snapshot.point(for: CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude)))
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
