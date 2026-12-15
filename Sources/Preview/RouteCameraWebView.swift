import AppKit
import WebKit

final class RouteCameraWebView: WKWebView {
    var onRotate: ((Double) -> Void)?
    private var rotation = RouteScrollRotation()

    override func scrollWheel(with event: NSEvent) {
        if let angle = rotation.degrees(for: event) {
            if angle != 0 { onRotate?(angle) }
        } else {
            super.scrollWheel(with: event)
        }
    }
}

struct RouteScrollRotation {
    private var rotating = false

    mutating func degrees(for event: NSEvent) -> Double? {
        // Trackpad momentum can outlast the modifier key. Stop at the chosen heading.
        if !event.momentumPhase.isEmpty {
            return rotating ? 0 : nil
        }
        if event.phase.contains(.began) || event.phase.isEmpty {
            rotating = false
        }
        if !event.modifierFlags.isDisjoint(with: [.control, .option]) {
            rotating = true
        }
        guard rotating else { return nil }

        let x = event.scrollingDeltaX, y = event.scrollingDeltaY
        let delta = abs(y) >= abs(x) ? y : x
        let degreesPerUnit = event.hasPreciseScrollingDeltas ? 0.25 : 5.0
        return -Double(delta) * degreesPerUnit
    }
}
