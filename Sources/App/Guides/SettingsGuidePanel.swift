import SwiftUI

@MainActor
final class SettingsGuidePanel: NSPanel {
    static let quickLook = SettingsGuidePanel("Quick Look", guide: QuickLookGuide())
    static let fileAccess = SettingsGuidePanel("Files & Folders", guide: FileAccessGuide())

    private init<Guide: View>(_ section: String, guide: Guide) {
        let content = NSHostingView(rootView: guide)
        super.init(contentRect: NSRect(origin: .zero, size: content.fittingSize),
                   styleMask: [.titled, .closable, .nonactivatingPanel], backing: .buffered, defer: false)
        title = "FIT Preview · " + section
        contentView = content
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        level = .floating
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient]
        NotificationCenter.default.addObserver(self, selector: #selector(dismissGuide),
            name: NSApplication.didBecomeActiveNotification, object: NSApp)
        // Quick Look users return to Finder rather than activating the host.
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(applicationDeactivated(_:)),
            name: NSWorkspace.didDeactivateApplicationNotification, object: nil)
    }

    func showBesideSettings() {
        guard let screen = NSScreen.main else { return }
        let area = screen.visibleFrame.insetBy(dx: 16, dy: 16)
        setFrameTopLeftPoint(NSPoint(x: area.maxX - frame.width, y: area.maxY))
        orderFrontRegardless()
    }

    @objc private func dismissGuide() { orderOut(nil) }

    @objc private func applicationDeactivated(_ notification: Notification) {
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        if app?.bundleIdentifier == "com.apple.systempreferences" { dismissGuide() }
    }
}
