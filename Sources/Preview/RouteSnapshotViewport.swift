import MapKit

enum RouteSnapshotViewport {
    /// Grow the image and its geographic area equally, preserving the visible pixel density.
    static func padded(_ rect: MKMapRect, size: CGSize) -> (viewport: MKMapRect, size: CGSize) {
        let world = MKMapSize.world.width
        let factor = max(1, min(1.5, AppleMapSnapshotRequest.maximumDimension / max(size.width, size.height),
                                world / rect.width, 2 * min(rect.midY, world - rect.midY) / rect.height))
        let width = rect.width * factor
        let height = rect.height * factor
        return (MKMapRect(x: rect.midX - width / 2, y: max(0, rect.midY - height / 2),
                          width: width, height: height),
                CGSize(width: size.width * factor, height: size.height * factor))
    }

    static func fit(_ bounds: RouteBounds, size: NSSize) -> MKMapRect {
        let north = MKMapPoint(CLLocationCoordinate2D(latitude: max(-85, min(85, bounds.centerLatitude + bounds.latitudeSpan * 0.625)), longitude: bounds.centerLongitude))
        let south = MKMapPoint(CLLocationCoordinate2D(latitude: max(-85, min(85, bounds.centerLatitude - bounds.latitudeSpan * 0.625)), longitude: bounds.centerLongitude))
        let center = MKMapPoint(CLLocationCoordinate2D(latitude: max(-85, min(85, bounds.centerLatitude)), longitude: bounds.centerLongitude))
        var width = MKMapSize.world.width * min(360, bounds.longitudeSpan * 1.25) / 360
        var height = max(1, south.y - north.y)
        let aspect = max(1, size.width) / max(1, size.height)
        width = max(width, height * aspect)
        height = max(height, width / aspect)
        return constrained(MKMapRect(x: center.x - width / 2, y: (north.y + south.y) / 2 - height / 2, width: width, height: height))
    }

    static func zoom(_ rect: MKMapRect, factor: Double) -> MKMapRect {
        let width = max(32, min(MKMapSize.world.width, rect.size.width * factor))
        let scale = width / rect.size.width
        let height = rect.size.height * scale
        return constrained(MKMapRect(x: rect.midX - width / 2, y: rect.midY - height / 2, width: width, height: height))
    }

    static func pan(_ rect: MKMapRect, delta: NSPoint, size: NSSize,
                    projection: AppleMapProjection? = nil) -> MKMapRect {
        guard size.width > 0, size.height > 0 else { return rect }
        let scale = (projection ?? .fitted(to: rect)).scale
        guard scale.width > 0, scale.height < 0 else { return rect }
        return constrained(MKMapRect(x: rect.origin.x - delta.x / (scale.width * size.width),
                                     y: rect.origin.y - delta.y / (scale.height * size.height),
                                     width: rect.width, height: rect.height))
    }

    static func imageFrame(_ source: MKMapRect, projection: AppleMapProjection,
                           showing target: MKMapRect, in bounds: NSRect) -> NSRect {
        let world = MKMapSize.world.width
        let dx = target.midX - source.midX
        let wrappedX = dx - (dx / world).rounded() * world
        // Limit backing storage while a rapid zoom is waiting for a replacement image.
        let width = bounds.width * min(2, source.width / target.width)
        let height = bounds.height * min(2, source.height / target.height)
        return NSRect(x: bounds.midX - width * (0.5 + wrappedX * projection.scale.width),
                      y: bounds.midY - height * (0.5 + (target.midY - source.midY) * projection.scale.height),
                      width: width, height: height)
    }

    static func resize(_ rect: MKMapRect, to size: NSSize) -> MKMapRect {
        let height = rect.width * size.height / size.width
        return constrained(MKMapRect(x: rect.minX, y: rect.midY - height / 2,
                                     width: rect.width, height: height))
    }

    private static func constrained(_ rect: MKMapRect) -> MKMapRect {
        let world = MKMapSize.world.width
        let width = min(world, rect.width)
        let x = ((rect.midX.truncatingRemainder(dividingBy: world) + world).truncatingRemainder(dividingBy: world)) - width / 2
        let height = min(world, rect.height)
        return MKMapRect(x: x, y: max(0, min(world - height, rect.midY - height / 2)), width: width, height: height)
    }
}
