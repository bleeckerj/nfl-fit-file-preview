import AppKit
import OSLog

@MainActor
enum RouteOpener {
    static func openFileAccessSettings(reply: @escaping (Bool) -> Void) {
        openInHost(MapResourceConnection.fileAccessLink, reply: reply)
    }

    static func open(_ bookmark: Data, reply: @escaping (Bool) -> Void) {
        let logger = Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "RouteOpen")
        guard bookmark.count <= 65536 else { reply(false); return }
        var stale = false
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
        openInHost(file, reply: reply)
    }

    private static func openInHost(_ file: URL, reply: @escaping (Bool) -> Void) {
        let logger = Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "RouteOpen")
        let service = Bundle.main
        let preview = service.bundleURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let host = preview.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let verification = service.bundleIdentifier == "com.nearfuturelaboratory.fitpreview.mapcheck.quicklook.mapresources"
        let id = "com.nearfuturelaboratory.fitpreview" + (verification ? ".mapcheck" : "")
        guard service.bundleURL.pathExtension == "xpc", preview.pathExtension == "appex",
              host.pathExtension == "app", service.bundleIdentifier == id + ".quicklook.mapresources" else {
            reply(false); return
        }
        let extensions = verification ? ["fitmapcheck"] : ["fit", "gpx", "tcx", "kml"]
        guard file == MapResourceConnection.fileAccessLink ||
            (file.isFileURL && extensions.contains(file.pathExtension.lowercased())) else { reply(false); return }
        let options = NSWorkspace.OpenConfiguration()
        options.activates = !verification
        options.addsToRecentItems = !verification && file.isFileURL
        let destination = verification && file == MapResourceConnection.fileAccessLink
            ? URL(string: "fitpreview-mapcheck://settings/files-and-folders")! : file
        NSWorkspace.shared.open([destination], withApplicationAt: host, configuration: options) { app, error in
            logger.notice("Open result: \((error as NSError?)?.code ?? 0, privacy: .public)")
            reply(app?.bundleIdentifier == id && error == nil)
        }
    }
}
