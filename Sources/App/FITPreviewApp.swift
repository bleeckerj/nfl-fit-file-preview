import SwiftUI
import AppKit
import UniformTypeIdentifiers

@main
struct FITPreviewApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("FIT Preview", id: "setup") {
            SetupView(openRoute: delegate.chooseRoute)
        }
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open…", action: delegate.chooseRoute).keyboardShortcut("o")
            }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var windows: [NSWindow: Task<Void, Never>] = [:]

    func chooseRoute() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ["fit", "gpx", "tcx", "kml"].flatMap {
            UTType.types(tag: $0, tagClass: .filenameExtension, conformingTo: .data)
        }
        panel.allowsMultipleSelection = true
        panel.begin { [weak self] result in
            if result == .OK { for url in panel.urls { self?.show(url) } }
        }
    }

    func application(_ sender: NSApplication, openFiles filenames: [String]) {
        for path in filenames { show(URL(fileURLWithPath: path)) }
        sender.reply(toOpenOrPrint: .success)
    }

    private func show(_ url: URL) {
        let preview = RoutePreviewView(frame: NSRect(x: 0, y: 0, width: 1080, height: 740))
        let window = NSWindow(contentRect: preview.frame, styleMask: [.titled, .resizable, .closable, .miniaturizable],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentMinSize = NSSize(width: 600, height: 480)
        window.title = url.lastPathComponent
        window.representedURL = url
        window.contentView = preview
        window.center()
        preview.loading(filename: url.lastPathComponent)
        window.makeKeyAndOrderFront(nil)
        let decode = Task.detached(priority: .userInitiated) { try RouteFileDecoder.decode(url: url) }
        windows[window] = Task {
            await withTaskCancellationHandler {
                do {
                    let summary = try await decode.value
                    if !Task.isCancelled { preview.display(summary, url: url, editing: true) }
                } catch {
                    if !Task.isCancelled { preview.showError(error) }
                }
            } onCancel: { decode.cancel() }
        }
    }

    func windowWillClose(_ notification: Notification) {
        if let window = notification.object as? NSWindow { windows.removeValue(forKey: window)?.cancel() }
    }
}
