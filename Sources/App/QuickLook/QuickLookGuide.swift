import SwiftUI

struct QuickLookGuide: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Turn on both, then click Done.").font(.headline)
            QuickLookTargets(compact: true)
            Divider()
            Text("If you see a list, click \(Image(systemName: "info.circle")) beside **Quick Look** or **FIT Preview**.")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("If you see a list, click the info button beside Quick Look or FIT Preview.")
        }
        .padding(16)
        .frame(width: 256, alignment: .leading)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

/// Keep the switch names in view without reading or controlling System Settings.
@MainActor
final class QuickLookGuidePanel: NSPanel {
    static let shared = QuickLookGuidePanel()

    private init() {
        let content = NSHostingView(rootView: QuickLookGuide())
        super.init(contentRect: NSRect(origin: .zero, size: content.fittingSize),
                   styleMask: [.titled, .closable, .nonactivatingPanel], backing: .buffered, defer: false)
        title = "FIT Preview · Quick Look"
        contentView = content
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        level = .floating
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient]
        NotificationCenter.default.addObserver(self, selector: #selector(dismissGuide),
            name: NSApplication.didBecomeActiveNotification, object: NSApp)
    }

    func showBesideSettings() {
        guard let screen = NSScreen.main else { return }
        let area = screen.visibleFrame.insetBy(dx: 16, dy: 16)
        setFrameTopLeftPoint(NSPoint(x: area.maxX - frame.width, y: area.maxY))
        orderFrontRegardless()
    }

    @objc private func dismissGuide() { orderOut(nil) }
}
