import AppKit

enum MapboxSettingsLink {
    static let url = URL(string: "fitpreview://settings/mapbox")!
    static let request = Notification.Name("FITPreviewShowMapboxSettings")
    static let directions = "Open FIT Preview in Applications and choose FIT Preview → Settings… (⌘,)."

    @MainActor
    static func open(failed: @escaping () -> Void) {
        #if FIT_APP
        NotificationCenter.default.post(name: request, object: nil)
        #else
        openContainer(identifier: "com.nearfuturelaboratory.fitpreview", link: url, activate: true, failed: failed)
        #endif
    }

    @MainActor
    static func openContainer(identifier: String, link: URL, activate: Bool, failed: @escaping () -> Void) {
        let container = Bundle.main.bundleURL.deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        // Quick Look can read its own metadata, but the containing app is outside its sandbox.
        guard container.pathExtension == "app", Bundle.main.bundleIdentifier == identifier + ".quicklook" else {
            failed()
            return
        }
        let options = NSWorkspace.OpenConfiguration()
        options.activates = activate
        NSWorkspace.shared.open([link], withApplicationAt: container, configuration: options) { application, error in
            if application == nil || error != nil { DispatchQueue.main.async { failed() } }
        }
    }
}
