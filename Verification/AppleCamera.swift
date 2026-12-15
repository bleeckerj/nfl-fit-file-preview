import AppKit
import MapKit

/// Check projected route positions against independent samples from live MapKit snapshots.
@main
struct AppleCameraCheck {
    @MainActor static func main() async throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let center = MKMapPoint(CLLocationCoordinate2D(latitude: 40.78, longitude: -73.97))
        let size = CGSize(width: 900, height: 500)
        for scale in [50.0, 500.0] {
            let rect = MKMapRect(x: center.x - 450 * scale, y: center.y - 250 * scale,
                                 width: 900 * scale, height: 500 * scale)
            for (pitch, heading) in [(0, 0.0), (45, 0), (0, 90), (45, 135), (60, 345)] {
                let request = AppleMapSnapshotRequest(viewport: rect, size: size, dark: false,
                                                      pitch: pitch, heading: heading)
                guard let loader = request.snapshotter() else { exit(1) }
                let snapshot = try await loader.start()
                let model = AppleMapProjection.calibrated(snapshot, viewport: rect)
                var worst = 0.0, count = 0
                for x in stride(from: -400, through: 400, by: 50) {
                    for y in stride(from: -400, through: 400, by: 50) {
                        let coordinate = MKMapPoint(x: center.x + Double(x) * scale,
                                                    y: center.y + Double(y) * scale).coordinate
                        let expected = snapshot.point(for: coordinate)
                        guard CGRect(origin: .zero, size: size).contains(expected) else { continue }
                        guard let point = model.point(for: coordinate, viewport: rect) else { exit(2) }
                        worst = max(worst, hypot(point.x * size.width - expected.x, point.y * size.height - expected.y))
                        count += 1
                    }
                }
                print("Scale", scale, "tilt", pitch, "heading", heading, "samples", count, "max error", worst)
                guard count > 30, worst < 1 else { exit(3) }
                if pitch > 0 && hypot(model.depth.x, model.depth.y) * rect.height < 0.01 { exit(4) }
                if heading == 90 && abs(model.cross.width) * rect.width < 0.5 { exit(5) }
            }
        }
    }
}
