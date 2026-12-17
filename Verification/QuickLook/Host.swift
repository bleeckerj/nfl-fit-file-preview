import AppKit
import OSLog

// The offscreen preview sends its test document or a settings link to this hidden host.
@main
@MainActor
final class VerificationHost: NSObject, NSApplicationDelegate {
    private var routeRun: UUID?
    private var receivedFileAccess = false

    static func main() {
        let app = NSApplication.shared
        let delegate = VerificationHost()
        app.setActivationPolicy(.prohibited)
        app.delegate = delegate
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { app.terminate(nil) }
        withExtendedLifetime(delegate) { app.run() }
    }

    func application(_ sender: NSApplication, open urls: [URL]) {
        let logger = Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "QuickLookVerification")
        for url in urls {
            if url.isFileURL, url.lastPathComponent == "central.fitmapcheck",
               let contents = try? String(contentsOf: url, encoding: .utf8),
               let run = UUID(uuidString: String(contents.prefix(36))) {
                routeRun = run
                logger.notice("run=\(run.uuidString, privacy: .public) route-handoff PASS")
            } else if url.absoluteString == "fitpreview-mapcheck://settings/files-and-folders" {
                receivedFileAccess = true
            } else if url.scheme == "fitpreview-mapcheck", url.host == "settings",
                      let run = UUID(uuidString: url.lastPathComponent) {
                logger.notice("run=\(run.uuidString, privacy: .public) settings-handoff PASS")
                sender.terminate(nil)
            }
        }
        if let run = routeRun, receivedFileAccess {
            logger.notice("run=\(run.uuidString, privacy: .public) file-access-handoff PASS")
        }
    }
}
