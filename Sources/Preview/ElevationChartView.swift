import AppKit

final class ElevationChartView: NSView {
    private var elevation = RouteElevation()

    override var isFlipped: Bool { true }

    func display(_ value: RouteElevation) {
        elevation = value
        isHidden = !value.hasProfile
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        let range = [value.minimum, value.maximum].compactMap { $0 }.map {
            MetadataFormatter.length($0.value, elevation: true)
        }.joined(separator: " to ")
        setAccessibilityLabel("Elevation profile, \(range)" + (value.hasPartialCoverage ? ", incomplete coverage" : ""))
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.textBackgroundColor.setFill()
        bounds.fill()
        guard elevation.hasProfile else { return }
        let points = elevation.segments.flatMap { $0 }
        guard let minimum = points.map(\.elevationMeters).min(), let maximum = points.map(\.elevationMeters).max() else { return }
        let plot = NSRect(x: 80, y: 24, width: max(1, bounds.width - 104), height: max(1, bounds.height - 48))
        let padding = max(1, (maximum - minimum) * 0.08)
        let lower = minimum - padding
        let upper = maximum + padding
        let distance = max(1, elevation.distanceMeters)
        let font = NSFont.systemFont(ofSize: 10)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.secondaryLabelColor]
        ("Elevation" as NSString).draw(at: NSPoint(x: plot.minX, y: 4), withAttributes: attributes)
        (MetadataFormatter.length(maximum, elevation: true) as NSString)
            .draw(at: NSPoint(x: 8, y: plot.minY), withAttributes: attributes)
        (MetadataFormatter.length(minimum, elevation: true) as NSString)
            .draw(at: NSPoint(x: 8, y: plot.maxY - 12), withAttributes: attributes)
        (MetadataFormatter.length(0) as NSString).draw(at: NSPoint(x: plot.minX, y: plot.maxY + 5), withAttributes: attributes)
        let endpoint = MetadataFormatter.length(elevation.distanceMeters) as NSString
        endpoint.draw(at: NSPoint(x: plot.maxX - endpoint.size(withAttributes: attributes).width,
                                 y: plot.maxY + 5), withAttributes: attributes)
        NSColor.separatorColor.setStroke()
        let axis = NSBezierPath()
        axis.move(to: NSPoint(x: plot.minX, y: plot.minY))
        axis.line(to: NSPoint(x: plot.minX, y: plot.maxY))
        axis.line(to: NSPoint(x: plot.maxX, y: plot.maxY))
        axis.stroke()
        NSColor.systemBlue.setStroke()
        for segment in elevation.segments where segment.count > 1 {
            let path = NSBezierPath()
            path.lineWidth = 1.5
            for (index, point) in ElevationChartGeometry.reduced(segment, distance: distance, columns: Int(plot.width)).enumerated() {
                let position = NSPoint(x: plot.minX + point.distanceMeters / distance * plot.width,
                    y: plot.maxY - (point.elevationMeters - lower) / (upper - lower) * plot.height)
                if index == 0 { path.move(to: position) } else { path.line(to: position) }
            }
            path.stroke()
        }
    }
}
