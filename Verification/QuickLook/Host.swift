import AppKit
import OSLog

// The offscreen preview sends its test document or a settings link to this hidden host.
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
        guard let url = urls.first else { return }
        let logger = Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "QuickLookVerification")
        if url.isFileURL, url.lastPathComponent == "central.fitmapcheck",
           let contents = try? String(contentsOf: url, encoding: .utf8),
           let run = UUID(uuidString: String(contents.prefix(36))) {
            logger.notice("run=\(run.uuidString, privacy: .public) route-handoff PASS")
            return
        }
        guard url.scheme == "fitpreview-mapcheck", url.host == "settings",
              let run = UUID(uuidString: url.lastPathComponent) else { return }
        logger.notice("run=\(run.uuidString, privacy: .public) settings-handoff PASS")
        sender.terminate(nil)
    }
}
