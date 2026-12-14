import AppKit
import WebKit

final class RouteCameraWebView: WKWebView {
    var onRotate: ((Double) -> Void)?
    private var rotating = false

    override func scrollWheel(with event: NSEvent) {
        // Trackpad momentum can outlast the modifier key. Stop at the chosen heading.
        if !event.momentumPhase.isEmpty {
            if !rotating { super.scrollWheel(with: event) }
            return
        }
        if event.phase.contains(.began) || event.phase.isEmpty {
            rotating = false
        }
        if !event.modifierFlags.isDisjoint(with: [.control, .option]) {
            rotating = true
        }
        guard rotating else {
            super.scrollWheel(with: event)
            return
        }

        let x = event.scrollingDeltaX, y = event.scrollingDeltaY
        let delta = abs(y) >= abs(x) ? y : x
        let degreesPerUnit = event.hasPreciseScrollingDeltas ? 0.25 : 5.0
        if delta != 0 { onRotate?(-Double(delta) * degreesPerUnit) }
    }
}
