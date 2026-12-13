import AppKit
import OSLog

// Only the signed live test asks this hidden host to accept a settings link.
@main
@MainActor
final class VerificationHost: NSObject, NSApplicationDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = VerificationHost()
        app.setActivationPolicy(.prohibited)
        app.delegate = delegate
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { app.terminate(nil) }
        withExtendedLifetime(delegate) { app.run() }
    }

    func application(_ sender: NSApplication, open urls: [URL]) {
        guard let url = urls.first, url.scheme == "fitpreview-mapcheck", url.host == "settings",
              let run = UUID(uuidString: url.lastPathComponent) else { return }
        let logger = Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "QuickLookVerification")
        logger.notice("run=\(run.uuidString, privacy: .public) settings-handoff PASS")
        sender.terminate(nil)
    }
}
