import SwiftUI
import XCTest

@MainActor
final class SettingsLayoutTests: XCTestCase {
    private var fieldsByWidth: [CGFloat: NSRect] = [:]

    func testMapboxSignupOpensRegistration() throws {
        var opened: URL?
        let link = MapboxSignupLink().environment(\.openURL, OpenURLAction { url in
            opened = url
            return .handled
        })
        try click(link) { NSPoint(x: $0.midX, y: $0.midY) }
        XCTAssertEqual(opened?.absoluteString, "https://account.mapbox.com/auth/signup/")
        XCTAssertNotEqual(opened, FITPreviewLinks.account)
    }

    func testMapboxTokenGuideFitsNarrowSettingsWindow() throws {
        for replacing in [false, true] {
            let host = NSHostingView(rootView: MapboxTokenGuide(replacing: replacing))
            host.setFrameSize(host.fittingSize)
            XCTAssertLessThan(host.bounds.width, 460)
            XCTAssertLessThan(host.bounds.height, 525)
            host.layoutSubtreeIfNeeded()
            try capture(host, name: replacing ? "token-replace" : "token-save")
        }
    }

    func testSettingsWidthsAndMessages() throws {
        for width: CGFloat in [460, 530] {
            let vault = TestMapboxVault()
            let name = "FITPreviewLayout." + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
            defer { defaults.removePersistentDomain(forName: name) }
            let store = MapboxStore(vault: vault, preferences: defaults)
            let model = MapboxSettingsModel(store: store)
            try render(SettingsView(model: model), width: width, name: "empty")
            vault.missingEntitlement = true
            store.refresh()
            try render(SettingsView(model: model), width: width, name: "permission")
            vault.missingEntitlement = false
            store.refresh()
            try store.saveVerified("pk." + UUID().uuidString, at: Date())
            try render(SettingsView(model: model), width: width, name: "verified")
            store.report(.forbidden, for: try XCTUnwrap(store.credentialID))
            try render(SettingsView(model: model), width: width, name: "restricted")
            XCTAssertEqual(store.status.check, .forbidden)
            XCTAssertFalse(store.status.enabled)
            model.input = String(repeating: "X", count: 256)
            try render(SettingsView(model: model), width: width, name: "editing", focus: true)
        }
        try render(SetupView(openRoute: {}, openSettings: {}), width: 480, name: "welcome")
    }

    func testGuideKeepsBothNamesVisibleWithoutTakingFocus() throws {
        let panel = SettingsGuidePanel.quickLook
        XCTAssertTrue(panel.styleMask.contains([.nonactivatingPanel, .closable]))
        XCTAssertFalse(panel.hidesOnDeactivate)
        XCTAssertTrue(panel.isMovableByWindowBackground)
        XCTAssertEqual(panel.level, .floating)
        let guide = try XCTUnwrap(panel.contentView)
        XCTAssertEqual(guide.bounds.width, 256, accuracy: 1)
        XCTAssertEqual(guide.bounds.height, guide.fittingSize.height, accuracy: 1)
        XCTAssertLessThanOrEqual(guide.bounds.height, 200)
        guide.layoutSubtreeIfNeeded()
        try capture(guide, name: "quick-look-guide")
    }

    func testFileAccessGuideAndRetryLifecycle() throws {
        let guide = try XCTUnwrap(SettingsGuidePanel.fileAccess.contentView)
        XCTAssertEqual(guide.bounds.width, 268, accuracy: 1)
        XCTAssertEqual(guide.bounds.height, guide.fittingSize.height, accuracy: 1)
        guide.layoutSubtreeIfNeeded()
        try capture(guide, name: "folder-guide")
        let path = "/Users/test/Downloads/" + String(repeating: "Long directory/", count: 8)
        let file = URL(fileURLWithPath: path + String(repeating: "Long ride ", count: 13) + ".fit")
        let blocked = try XCTUnwrap(RouteFileAccess(POSIXError(.EPERM), at: file, operation: .read))
        let save = try XCTUnwrap(RouteFileAccess(POSIXError(.EACCES), at: URL(fileURLWithPath: "/Volumes/OMATA/ride.png"), operation: .save))
        for size in [NSSize(width: 900, height: 620), NSSize(width: 420, height: 480)] {
            let rect = NSRect(origin: .zero, size: size)
            let view = RoutePreviewView(frame: rect, openRoute: { _, done in done(false) })
            let panel = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
            panel.appearance = NSAppearance(named: .aqua)
            panel.contentView = view
            defer { panel.contentView = nil }
            let stack = try XCTUnwrap(view.subviews.compactMap { $0 as? NSStackView }.first)
            let stage = try XCTUnwrap(stack.arrangedSubviews.compactMap { $0 as? RouteFrameStage }.first)
            func help() -> NSHostingView<FileAccessHelp>? {
                stage.subviews.compactMap { $0 as? NSHostingView<FileAccessHelp> }.first
            }
            var attempts = 0
            view.loading(filename: file.lastPathComponent)
            view.showError(blocked) { attempts += 1 }
            view.layoutSubtreeIfNeeded()
            let first = try XCTUnwrap(help())
            XCTAssertEqual(first.frame, stage.bounds)
            try capture(view, name: "permission-read")
            view.loading(filename: "second.gpx")
            XCTAssertNil(help())
            view.showError(blocked) { attempts += 1 }
            first.rootView.retry()
            XCTAssertEqual(attempts, 0)
            let second = try XCTUnwrap(help())
            second.rootView.retry()
            second.rootView.retry()
            XCTAssertEqual(attempts, 1)
            XCTAssertNil(help())
            view.showError(FITPreviewError.malformed) { XCTFail("Unexpected retry") }
            XCTAssertNil(help())
            stage.fileAccess.present(save, in: stage) { XCTFail("Canceled export retried") }
            view.layoutSubtreeIfNeeded()
            try capture(view, name: "permission-save")
            try XCTUnwrap(help()).rootView.cancel()
            XCTAssertNil(help())
        }
    }

    func testTipLinkOpensProfile() throws {
        var opened: URL?
        let link = TipLink().environment(\.openURL, OpenURLAction { url in
            opened = url
            return .handled
        })
        try click(link) { NSPoint(x: $0.midX, y: $0.midY) }
        XCTAssertEqual(opened?.absoluteString, "https://ko-fi.com/nearfuturelaboratory")
    }

    func testQuickLookSetupButton() throws {
        var requests = 0
        let view = QuickLookSetupView { requests += 1 }.frame(width: 424)
        try click(view) { NSPoint(x: $0.minX + 85, y: $0.minY + 26) }
        XCTAssertEqual(requests, 1)
    }

    func testFileAccessButtonsWhenSettingsIsUnavailable() throws {
        let url = URL(fileURLWithPath: "/Users/test/Documents/Ride.fit")
        let issue = try XCTUnwrap(RouteFileAccess(POSIXError(.EPERM), at: url, operation: .read))
        var requests = 0
        var attempts = 0
        let view = FileAccessHelp(issue: issue, retry: { attempts += 1 }, cancel: {},
                                  openSettings: { reply in requests += 1; reply(false) })
            .frame(width: 420, height: 320)
        try click(view, after: { host in
            XCTAssertEqual(requests, 1)
            XCTAssertEqual(attempts, 0)
            try self.capture(host, name: "permission-fallback")
            try self.sendClick(to: XCTUnwrap(host.window), at: NSPoint(x: 360, y: 55))
        }) { NSPoint(x: $0.minX + 100, y: $0.midY - 55) }
        XCTAssertEqual(attempts, 1)
    }

    private func click<Content: View>(_ view: Content, after: ((NSView) throws -> Void)? = nil,
                                      at point: (NSRect) -> NSPoint) throws {
        let host = NSHostingView(rootView: view)
        let window = NSPanel(contentRect: NSRect(origin: NSPoint(x: -20000, y: -20000), size: host.fittingSize),
                             styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        window.contentView = host
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        try sendClick(to: window, at: point(window.contentLayoutRect))
        try after?(host)
    }

    private func sendClick(to window: NSWindow, at center: NSPoint) throws {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try XCTUnwrap(NSEvent.mouseEvent(with: type, location: center, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
            NSApp.sendEvent(event)
        }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    }

    func testTipLinkInQuickLookAndFrameEditor() throws {
        let a = try XCTUnwrap(RouteCoordinate(latitude: 34, longitude: -118))
        let b = try XCTUnwrap(RouteCoordinate(latitude: 34.1, longitude: -118.1))
        var route = RouteSummary(filename: "route.gpx", segments: [[a, b]], date: nil,
                                 distanceMeters: 14500, durationSeconds: 5000, durationIsElapsed: true)
        route.metadata.name = String(repeating: "Long route name ", count: 10)
        for (width, height) in [(1080, 740), (900, 620), (600, 480), (420, 560)] {
            let view = RoutePreviewView(frame: NSRect(x: 0, y: 0, width: width, height: height))
            let window = NSWindow(contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = view
            defer { window.contentView = nil }
            view.display(route)
            func find<T: NSView>(_ parent: NSView, _ type: T.Type, matching: (T) -> Bool = { _ in true }) -> T? {
                if let match = parent as? T, matching(match) { return match }
                for child in parent.subviews {
                    if let match = find(child, type, matching: matching) { return match }
                }
                return nil
            }
            let tip = try XCTUnwrap(find(view, NSHostingView<TipLink>.self))
            let map = try XCTUnwrap(find(view, RouteMapContainer.self))
            let button = try XCTUnwrap(find(view, NSButton.self) { $0.title == "Frame & Save" })
            let title = try XCTUnwrap(find(view, NSTextField.self) { $0.stringValue == route.metadata.name })
            func box(_ item: NSView) -> NSRect { item.convert(item.bounds, to: view) }
            view.layoutSubtreeIfNeeded()
            let initial = box(tip)
            for editing in [false, true] {
                if editing { view.toggleFrame() }
                view.layoutSubtreeIfNeeded()
                XCTAssertFalse(tip.isHiddenOrHasHiddenAncestor)
                XCTAssertEqual(box(tip), initial)
                XCTAssertEqual(box(tip).maxX, view.bounds.maxX - 20, accuracy: 1)
                XCTAssertEqual(box(tip).maxX, button.alignmentRect(forFrame: box(button)).maxX, accuracy: 1)
                XCTAssertGreaterThanOrEqual(box(title).width, 140)
                XCTAssertGreaterThanOrEqual(tip.bounds.width, tip.fittingSize.width - 1)
                XCTAssertGreaterThanOrEqual(box(tip).minY, box(map.controls).maxY)
                XCTAssertTrue(view.bounds.contains(box(tip)))
                try capture(view, name: editing ? "frame" : "preview")
            }
        }
    }

    private func render<Content: View>(_ content: Content, width: CGFloat, name: String, focus: Bool = false) throws {
        let host = NSHostingView(rootView: content.frame(width: width))
        let size = host.fittingSize
        XCTAssertEqual(size.width, width, accuracy: 1)
        XCTAssertLessThanOrEqual(size.height, 525, "\(name) at \(width)")
        let rect = NSRect(origin: .zero, size: NSSize(width: width, height: name == "welcome" ? size.height : 525))
        let window = NSWindow(contentRect: rect, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = host
        host.frame = rect
        host.layoutSubtreeIfNeeded()
        func field(_ view: NSView) -> NSSecureTextField? {
            if let secure = view as? NSSecureTextField { return secure }
            return view.subviews.lazy.compactMap(field).first
        }
        if name != "welcome" {
            let secure = try XCTUnwrap(field(host))
            XCTAssertEqual(secure.isEnabled, name != "permission")
            if focus { XCTAssertTrue(window.makeFirstResponder(secure)) }
            host.layoutSubtreeIfNeeded()
            let box = secure.convert(secure.bounds, to: host)
            XCTAssertEqual(box.minX, width - box.maxX, accuracy: 1)
            XCTAssertGreaterThan(box.width, width - 70)
            if let reference = fieldsByWidth[width] {
                XCTAssertEqual(box.minX, reference.minX, accuracy: 1)
                XCTAssertEqual(box.maxX, reference.maxX, accuracy: 1)
                XCTAssertEqual(box.minY, reference.minY, accuracy: 1)
            } else { fieldsByWidth[width] = box }
            print("Settings \(name) at \(Int(width)) points, secure field \(box)")
        }
        try capture(host, name: name)
    }

    private func capture(_ host: NSView, name: String) throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(".build/SettingsCheck")
        guard FileManager.default.fileExists(atPath: folder.path) else { return }
        let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        try png.write(to: folder.appendingPathComponent("\(name)-\(Int(host.bounds.width)).png"))
    }
}
