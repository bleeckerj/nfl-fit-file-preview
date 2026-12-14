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
        XCTAssertEqual(FITPreviewLinks.support.host, "ko-fi.com")
        XCTAssertEqual(FITPreviewLinks.support.scheme, "https")
        XCTAssertNil(FITPreviewLinks.support.query)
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
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(".build/SettingsCheck")
        guard FileManager.default.fileExists(atPath: folder.path) else { return }
        let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        try png.write(to: folder.appendingPathComponent("\(name)-\(Int(width)).png"))
    }
}
