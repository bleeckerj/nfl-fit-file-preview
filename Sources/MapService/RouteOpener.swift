import AppKit
import OSLog

@MainActor
enum RouteOpener {
    static func open(_ bookmark: Data, reply: @escaping (Bool) -> Void) {
        let logger = Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "RouteOpen")
        let service = Bundle.main
        let preview = service.bundleURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let host = preview.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        var stale = false
        let verification = service.bundleIdentifier == "com.nearfuturelaboratory.fitpreview.mapcheck.quicklook.mapresources"
        let id = "com.nearfuturelaboratory.fitpreview" + (verification ? ".mapcheck" : "")
        guard service.bundleURL.pathExtension == "xpc", preview.pathExtension == "appex",
              host.pathExtension == "app", service.bundleIdentifier == id + ".quicklook.mapresources",
              bookmark.count <= 65536 else { logger.error("Invalid container or bookmark size"); reply(false); return }
        let file: URL
        do {
            file = try URL(resolvingBookmarkData: bookmark, options: [.withoutUI, .withoutMounting],
                           relativeTo: nil, bookmarkDataIsStale: &stale)
        } catch {
            logger.error("Bookmark resolution failed: \((error as NSError).code, privacy: .public)")
            reply(false); return
        }
        guard !stale, file.isFileURL,
              (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
        else { logger.error("Stale or unreadable file"); reply(false); return }
        let extensions = verification ? ["fitmapcheck"] : ["fit", "gpx", "tcx", "kml"]
        guard extensions.contains(file.pathExtension.lowercased()) else { reply(false); return }
        let options = NSWorkspace.OpenConfiguration()
        options.activates = !verification
        options.addsToRecentItems = !verification
        NSWorkspace.shared.open([file], withApplicationAt: host, configuration: options) { app, error in
            logger.notice("Open result: \((error as NSError?)?.code ?? 0, privacy: .public)")
            reply(app?.bundleIdentifier == id && error == nil)
        }
    }
}
