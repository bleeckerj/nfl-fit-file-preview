import SwiftUI
import AppKit
import UniformTypeIdentifiers

@main
enum FITPreviewMain {
    @MainActor static func main() {
        #if DEBUG
        if CommandLine.arguments.dropFirst().elementsEqual(["--check-mapbox-keychain"]) {
            exit(DevelopmentMapbox.checkKeychain())
        }
        if CommandLine.arguments.dropFirst().elementsEqual(["--import-development-mapbox"]) {
            Task { @MainActor in
                exit(await DevelopmentMapbox.importIfMissing())
            }
            dispatchMain()
        }
        #endif
        FITPreviewApp.main()
    }
}

struct FITPreviewApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("FIT Preview", id: "setup") {
            SetupView(openRoute: delegate.chooseRoute, openSettings: delegate.showSettings)
        }
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings…", action: delegate.showSettings).keyboardShortcut(",", modifiers: .command)
                Button("Quick Look Settings…", action: QuickLookSettings.show)
            }
            CommandGroup(replacing: .newItem) {
                Button("Open…", action: delegate.chooseRoute).keyboardShortcut("o")
            }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var windows: [NSWindow: Task<Void, Never>] = [:]
    private var settingsWindow: NSWindow?

    func applicationWillFinishLaunching(_ notification: Notification) {
        NotificationCenter.default.addObserver(self, selector: #selector(showSettings),
            name: MapboxSettingsLink.request, object: nil)
    }

    @objc func showSettings() {
        if let settingsWindow {
            settingsWindow.makeKeyAndOrderFront(nil)
            return
        }
        let model = MapboxSettingsModel(store: .shared)
        let controller = NSHostingController(rootView: SettingsView(model: model))
        let window = NSWindow(contentViewController: controller)
        window.title = "FIT Preview Settings"
        window.styleMask = [.titled, .closable, .resizable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.setContentSize(NSSize(width: 530, height: 525))
        window.contentMinSize = NSSize(width: 460, height: 525)
        window.contentMaxSize = NSSize(width: 640, height: 525)
        window.center()
        settingsWindow = window
        window.makeKeyAndOrderFront(nil)
    }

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

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            if url == MapboxSettingsLink.url { showSettings() }
            else if url == MapResourceConnection.fileAccessLink { FileAccessSettings.show() }
            else if url.isFileURL { show(url) }
        }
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
        window.makeKeyAndOrderFront(nil)
        read(url, in: window, preview: preview)
    }

    private func read(_ url: URL, in window: NSWindow, preview: RoutePreviewView) {
        windows[window]?.cancel()
        preview.loading(filename: url.lastPathComponent)
        let decode = Task.detached(priority: .userInitiated) { try RouteFileDecoder.decode(url: url) }
        windows[window] = Task { [weak self, weak window] in
            await withTaskCancellationHandler { [weak self, weak window, preview] in
                do {
                    let summary = try await decode.value
                    if !Task.isCancelled { preview.display(summary, url: url, editing: true) }
                } catch {
                    guard !Task.isCancelled else { return }
                    preview.showError(error) { [weak self, weak window, weak preview] in
                        guard let window, let preview else { return }
                        self?.read(url, in: window, preview: preview)
                    }
                }
            } onCancel: { decode.cancel() }
        }
    }

    func windowWillClose(_ notification: Notification) {
        if let window = notification.object as? NSWindow {
            if window === settingsWindow { settingsWindow = nil }
            windows.removeValue(forKey: window)?.cancel()
        }
    }
}
