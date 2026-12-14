import AppKit
import Security
import XCTest

final class TestMapboxVault: MapboxVault {
    var data: Data?
    var inaccessible = false
    var missingEntitlement = false
    func read() throws -> Data? {
        if missingEntitlement { throw MapboxKeychain.Failure(status: errSecMissingEntitlement) }
        if inaccessible { throw CocoaError(.fileReadNoPermission) }
        return data
    }
    func write(_ value: Data) throws {
        if missingEntitlement { throw MapboxKeychain.Failure(status: errSecMissingEntitlement) }
        if inaccessible { throw CocoaError(.fileWriteNoPermission) }
        data = value
    }
    func remove() throws {
        if missingEntitlement { throw MapboxKeychain.Failure(status: errSecMissingEntitlement) }
        if inaccessible { throw CocoaError(.fileWriteNoPermission) }
        data = nil
    }
}

@MainActor
final class MapboxTests: XCTestCase {
    private let first = "pk." + UUID().uuidString
    private let second = "pk." + UUID().uuidString

    func testAuthorizationAndSanitizingTileJSON() throws {
        for bad in ["", "sk." + UUID().uuidString, "pk.invalid token", "pk.", "pk.bad&query"] {
            XCTAssertNil(MapboxRequest.authorize(MapboxRequest.sample, token: bad))
        }
        XCTAssertNil(MapboxRequest.authorize(URL(string: "https://tiles.openfreemap.org/planet")!, token: first))
        let url = try XCTUnwrap(MapboxRequest.authorize(MapboxRequest.sample, token: first))
        XCTAssertEqual(url.path, "/v4/mapbox.satellite/1/0/0@2x.jpg90")
        XCTAssertEqual(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value, first)
        let template = "https://a.tiles.mapbox.com/v4/mapbox.satellite/{z}/{x}/{y}.jpg"
        let json = try JSONSerialization.data(withJSONObject: [
            "tiles": [template + "?access_token=" + first], "description": first, "maxzoom": 19
        ])
        let publicData = try XCTUnwrap(MapboxRequest.publicMetadata(json))
        let result = try XCTUnwrap(JSONSerialization.jsonObject(with: publicData) as? [String: Any])
        XCTAssertEqual(result["tiles"] as? [String], [template])
        XCTAssertEqual(result["maxzoom"] as? Int, 19)
        XCTAssertFalse(String(decoding: publicData, as: UTF8.self).contains(first))
    }

    func testValidationRequiresDecodableImagery() throws {
        for (code, expected) in [(401, MapboxCheck.invalid), (403, .forbidden), (429, .rateLimited), (503, .unavailable)] {
            XCTAssertEqual(MapboxCheck.response(data: nil, status: code, code: -1), expected)
        }
        XCTAssertEqual(MapboxCheck.response(data: nil, status: 0, code: NSURLErrorNotConnectedToInternet), .offline)
        XCTAssertEqual(MapboxCheck.response(data: Data("error".utf8), status: 200, code: 0), .unavailable)
        for width in [128, 512] {
            let bitmap = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: 512,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                bytesPerRow: 0, bitsPerPixel: 0))
            let data = bitmap.representation(using: .png, properties: [:])
            XCTAssertEqual(MapboxCheck.response(data: data, status: 200, code: 0), width == 512 ? .verified : .unavailable)
        }
    }

    func testCopyWithoutKeychainPermissionDoesNotRequestAToken() async {
        let vault = TestMapboxVault()
        vault.missingEntitlement = true
        let store = MapboxStore(vault: vault, preferences: nil)
        var calls = 0
        let model = MapboxSettingsModel(store: store) { _ in calls += 1; return .verified }
        model.input = first
        XCTAssertTrue(model.missingPermission)
        XCTAssertTrue(model.feedback.contains("signed FIT Preview in Applications"))
        XCTAssertFalse(model.canTest)
        await model.test()
        XCTAssertEqual(calls, 0)
        XCTAssertFalse(model.canSave)
        vault.missingEntitlement = false
        store.refresh()
        XCTAssertTrue(model.canTest)
        await model.test()
        XCTAssertTrue(model.canSave)
        vault.missingEntitlement = true
        model.save()
        XCTAssertTrue(model.feedback.contains("Keychain permission"))
        XCTAssertNil(vault.data)
        XCTAssertEqual(model.input, first)
    }

    func testSaveReplaceAndRemove() async throws {
        let vault = TestMapboxVault()
        let store = MapboxStore(vault: vault, preferences: nil)
        var calls = 0
        var result = MapboxCheck.verified
        let model = MapboxSettingsModel(store: store) { _ in calls += 1; return result }
        model.input = "sk." + UUID().uuidString
        await model.test()
        XCTAssertFalse(model.canSave)
        XCTAssertEqual(calls, 0)
        model.input = first
        await model.test()
        XCTAssertTrue(model.canSave)
        XCTAssertNil(store.activeToken)
        model.save()
        XCTAssertEqual(store.activeToken, first)
        XCTAssertEqual(model.input, "")
        let original = try XCTUnwrap(store.credentialID)
        for problem in [MapboxCheck.invalid, .forbidden, .rateLimited, .unavailable, .offline] {
            model.input = second
            result = problem
            await model.test()
            XCTAssertFalse(model.canSave)
            XCTAssertEqual(model.feedback, problem.message)
            model.save()
            XCTAssertEqual(store.activeToken, first)
        }
        result = .verified
        await model.test()
        vault.inaccessible = true
        model.save()
        XCTAssertEqual(store.activeToken, first)
        vault.inaccessible = false
        model.save()
        store.report(.invalid, for: original)
        XCTAssertEqual(store.activeToken, second)
        model.remove()
        XCTAssertNil(vault.data)
        XCTAssertNil(store.savedToken)
    }

    func testSharedPreferencesContainNoCredentialAndReopenAfterQuit() throws {
        let name = "FITPreviewTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let vault = TestMapboxVault()
        let time = Date(timeIntervalSince1970: 1234567890)
        try MapboxStore(vault: vault, preferences: defaults).saveVerified(first, at: time)
        let reader = MapboxStore(vault: vault, preferences: defaults)
        XCTAssertEqual(reader.activeToken, first)
        let metadata = try XCTUnwrap(defaults.data(forKey: "mapboxVerification"))
        XCTAssertFalse(String(decoding: metadata, as: UTF8.self).contains(first))
        let id = try XCTUnwrap(reader.credentialID)
        for response in [MapboxCheck.offline, .rateLimited, .unavailable] {
            reader.report(response, for: id)
            XCTAssertEqual(reader.activeToken, first)
            XCTAssertEqual(reader.status.lastVerified, time)
        }
        reader.report(.forbidden, for: id)
        XCTAssertNil(reader.activeToken)
        XCTAssertEqual(reader.savedToken, first)
        reader.report(.offline, for: id)
        XCTAssertNil(reader.activeToken)
        XCTAssertEqual(reader.status.check, .forbidden)
        reader.report(.verified, for: id)
        XCTAssertEqual(reader.activeToken, first)
        vault.inaccessible = true
        reader.refresh()
        XCTAssertTrue(reader.status.inaccessible)
        XCTAssertNil(reader.activeToken)
        vault.inaccessible = false
        reader.refresh()
        XCTAssertEqual(reader.activeToken, first)
        try MapboxStore(vault: vault, preferences: defaults).remove()
        reader.refresh()
        XCTAssertNil(reader.activeToken)
        XCTAssertNil(defaults.data(forKey: "mapboxVerification"))
    }

    func testEditingDuringValidationInvalidatesResult() async {
        let store = MapboxStore(vault: TestMapboxVault(), preferences: nil)
        var edit: (() -> Void)?
        let model = MapboxSettingsModel(store: store) { _ in edit?(); return .verified }
        edit = { [weak model] in model?.input = self.second }
        model.input = first
        await model.test()
        XCTAssertFalse(model.canSave)
        XCTAssertFalse(model.testing)
        XCTAssertNil(store.savedToken)
    }

    func testBothMenusAndFallback() throws {
        let store = MapboxStore(vault: TestMapboxVault(), preferences: nil)
        let resources = MapLibreResources(bundle: Bundle(for: Self.self), credentials: store)
        let container = RouteMapContainer(resources: resources)
        func menus(_ view: NSView) -> [MapStylePicker] {
            if let picker = view as? MapStylePicker { return [picker] }
            return view.subviews.flatMap(menus)
        }
        let pickers = menus(container.controls)
        XCTAssertEqual(pickers.count, 2)
        for menu in pickers {
            XCTAssertFalse(try XCTUnwrap(menu.item(withTitle: "Satellite")).isEnabled)
            XCTAssertTrue(menu.itemTitles.contains("Mapbox token required"))
            let previous = menu.selectedItem
            let width = menu.intrinsicContentSize.width
            var opened = false
            menu.onSettings = { opened = true }
            menu.selectItem(withTag: -2)
            XCTAssertTrue(menu.sendAction(menu.action, to: menu.target))
            XCTAssertTrue(opened)
            XCTAssertTrue(menu.selectedItem === previous)
            XCTAssertEqual(menu.intrinsicContentSize.width, width)
        }
        try store.saveVerified(first, at: Date())
        for menu in pickers {
            menu.onOpen?()
            XCTAssertTrue(menu.itemTitles.contains("Mapbox verified"))
            XCTAssertTrue(try XCTUnwrap(menu.item(withTitle: "Satellite")).isEnabled)
            XCTAssertTrue(try XCTUnwrap(menu.item(withTitle: "Blackbird")).isEnabled)
        }
        let trace = RouteTrace(width: 5, color: .red)
        container.trace = trace
        container.select(.satellite)
        let surface = try XCTUnwrap(pickers.first { !$0.itemTitles.contains("Apple Maps") })
        surface.selectItem(withTitle: "Blackbird")
        XCTAssertTrue(surface.sendAction(surface.action, to: surface.target))
        try store.saveVerified(second, at: Date())
        surface.onOpen?()
        XCTAssertEqual(container.selectedStyle, .satellite)
        XCTAssertEqual(surface.titleOfSelectedItem, "Blackbird")
        try store.remove()
        surface.onOpen?()
        XCTAssertEqual(container.selectedStyle, .apple)
        XCTAssertEqual(surface.titleOfSelectedItem, "Relief")
        XCTAssertEqual(container.trace, trace)
    }
}
