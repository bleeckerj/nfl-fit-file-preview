import SwiftUI
import XCTest

@MainActor
final class SettingsLayoutTests: XCTestCase {
    private var fieldsByWidth: [CGFloat: NSRect] = [:]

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
        let panel = QuickLookGuidePanel.shared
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

    private func click<Content: View>(_ view: Content, at point: (NSRect) -> NSPoint) throws {
        let host = NSHostingView(rootView: view)
        let window = NSPanel(contentRect: NSRect(origin: NSPoint(x: -20000, y: -20000), size: host.fittingSize),
                             styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        window.contentView = host
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        let center = point(window.contentLayoutRect)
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
