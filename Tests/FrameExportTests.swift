import AppKit
import XCTest
import WebKit

final class FrameModelTests: XCTestCase {
    func testPauseIsIncludedInElapsedTime() throws {
        let data = try FITFixture.file([FITFixture.session(timer: 3300, elapsed: 3900)])
        let summary = try FITRouteDecoder.decode(data: data, filename: "ride.fit")
        XCTAssertEqual(summary.durationSeconds, 3300)
        XCTAssertEqual(RouteFrame(summary).value(.elapsed), "1:05:00")
        let timerOnly = try FITFixture.file([FITFixture.session(timer: 3300, elapsed: nil)])
        let other = try FITRouteDecoder.decode(data: timerOnly, filename: "timer.fit")
        XCTAssertFalse(RouteFrame(other).available.contains(.elapsed))
    }

    func testFrameDimensionsAndFields() {
        var frame = RouteFrame(RouteSummary(filename: "ride.fit", segments: [], date: nil, distanceMeters: 0,
                                            durationSeconds: 100000, durationIsElapsed: true))
        XCTAssertEqual(frame.value(.elapsed), "27:46:40")
        XCTAssertEqual(frame.available, [.name, .elapsed, .distance])
        XCTAssertEqual(frame.fields, frame.available)
        for ratio in FrameRatio.allCases {
            frame.ratio = ratio
            for mask in 0..<128 {
                frame.fields = Set(FrameField.allCases.enumerated().compactMap { i, v in mask & (1 << i) != 0 ? v : nil })
                frame.lockView = true
                XCTAssertEqual(frame.viewSize, ratio.pixels)
                XCTAssertEqual(frame.outputSize.height, frame.viewSize.height + frame.footerHeight)
                frame.lockView = false
                XCTAssertEqual(frame.outputSize, ratio.pixels)
                XCTAssertEqual(frame.viewSize.height + frame.footerHeight, frame.outputSize.height)
                XCTAssertEqual(frame.footerHeight == 0, mask == 0)
            }
        }
    }
}

@MainActor
final class FrameViewTests: XCTestCase {
    func testRotatedTerrainCapture() async throws {
        let config = WKWebViewConfiguration()
        let source = """
        const tile = document.createElement('canvas');
        tile.width = tile.height = 512;
        const c = tile.getContext('2d');
        c.fillStyle = '#810000';
        c.fillRect(0, 0, 512, 512);
        const bytes = new Promise(resolve => tile.toBlob(resolve, 'image/png'));
        window.fetch = async () => new Response(await bytes);
        """
        config.userContentController.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let map = MapLibreRouteMapView(configuration: config, rendersTerrain: true)
        map.frame = NSRect(x: 0, y: 0, width: 384, height: 480)
        let window = NSWindow(contentRect: map.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = map
        defer { map.reset(); window.contentView = nil }
        let rendered = expectation(description: "Terrain ready")
        rendered.assertForOverFulfill = false
        map.onState = { if $0 == "rendered" { rendered.fulfill() } }
        let summary = RouteSummary(filename: "example.fit", segments: [[
            RouteCoordinate(latitude: 34, longitude: -118)!, RouteCoordinate(latitude: 34.01, longitude: -118.01)!
        ]], date: nil, distanceMeters: nil, durationSeconds: nil, durationIsElapsed: false)
        map.display(summary)
        await fulfillment(of: [rendered], timeout: 10)
        let size = FrameRatio.portrait.pixels
        let first = try await map.capture(size: size)
        map.rotate(15)
        let second = try await map.capture(size: size)
        XCTAssertNotEqual(first.tiffRepresentation, second.tiffRepresentation)
        let bitmap = try XCTUnwrap(NSBitmapImageRep(data: try XCTUnwrap(second.tiffRepresentation)))
        XCTAssertEqual(bitmap.pixelsWide, 1920)
        XCTAssertEqual(bitmap.pixelsHigh, 2400)
        XCTAssertGreaterThan(bitmap.colorAt(x: 960, y: 1200)?.alphaComponent ?? 0, 0.99)
        var cyanPixels = 0
        for y in stride(from: 500, to: 1900, by: 6) {
            for x in stride(from: 200, to: 1700, by: 6) {
                guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                if color.blueComponent > 0.9, color.greenComponent > 0.75, color.redComponent < 0.5 { cyanPixels += 1 }
            }
        }
        XCTAssertGreaterThan(cyanPixels, 20)
    }

    func testPreviewModesAndControlAlignment() throws {
        let point = RouteCoordinate(latitude: 34, longitude: -118)!
        var summary = RouteSummary(filename: "example.fit", segments: [[point, point]], date: Date(),
            distanceMeters: 1200, durationSeconds: 0, durationIsElapsed: true)
        summary.metadata.name = String(repeating: "Long route ", count: 36)
        summary.metadata.device = "Device"
        for size in [NSSize(width: 600, height: 480), NSSize(width: 900, height: 620), NSSize(width: 1200, height: 800)] {
            let preview = RoutePreviewView(frame: NSRect(origin: .zero, size: size))
            preview.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([preview.widthAnchor.constraint(equalToConstant: size.width),
                                         preview.heightAnchor.constraint(equalToConstant: size.height)])
            preview.display(summary, editing: true)
            preview.layoutSubtreeIfNeeded()
            let stack = try XCTUnwrap(preview.subviews.compactMap { $0 as? NSStackView }.first)
            let stage = try XCTUnwrap(stack.arrangedSubviews.compactMap { $0 as? RouteFrameStage }.first)
            let settings = stage.settings
            XCTAssertTrue(stage.editing)
            XCTAssertFalse(preview.hasAmbiguousLayout)
            XCTAssertEqual(stage.frame.width, size.width, accuracy: 1)
            XCTAssertGreaterThan(stage.frame.height, size.height - 130)
            XCTAssertTrue(stage.bounds.contains(stage.map.frame))
            let original = settings.save.frame
            for ratio in FrameRatio.allCases.indices {
                settings.ratio.selectedSegment = ratio
                settings.ratio.sendAction(settings.ratio.action, to: settings.ratio.target)
                preview.layoutSubtreeIfNeeded()
                let model = try XCTUnwrap(settings.settings)
                XCTAssertEqual(stage.map.frame.width, stage.map.frame.height * model.viewSize.width / model.viewSize.height, accuracy: 1)
                XCTAssertGreaterThan(stage.map.frame.width, 120)
                XCTAssertEqual(settings.save.frame, original)
                XCTAssertEqual(settings.save.frame.maxX, settings.ratio.frame.maxX, accuracy: 1)
                XCTAssertLessThan(settings.units.frame.maxY, settings.save.frame.minY)
            }
            preview.toggleFrame()
            preview.layoutSubtreeIfNeeded()
            XCTAssertFalse(stage.editing)
            XCTAssertEqual(stage.map.frame, stage.bounds)
            preview.loading(filename: "next.fit")
            XCTAssertNil(settings.settings)
        }
    }

    func testMapCaptureAndPNG() async throws {
        let map = MapLibreRouteMapView()
        map.frame = NSRect(x: 0, y: 0, width: 600, height: 480)
        let window = NSWindow(contentRect: map.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = map
        defer { map.reset(); window.contentView = nil }
        let summary = RouteSummary(filename: "example.fit", segments: [[
            RouteCoordinate(latitude: 34, longitude: -118)!, RouteCoordinate(latitude: 34.06, longitude: -118.01)!
        ]], date: nil, distanceMeters: 1000, durationSeconds: 600, durationIsElapsed: true)
        let rendered = expectation(description: "Route render")
        rendered.assertForOverFulfill = false
        map.onState = { if $0 == "rendered" { rendered.fulfill() } }
        map.allowsUnconfiguredMap = true
        map.display(summary)
        await fulfillment(of: [rendered], timeout: 25)
        let frame = RouteFrame(summary)
        let image = try await map.capture(size: frame.viewSize)
        let bytes = try FrameDrawing.png(frame, map: image)
        let bitmap = try XCTUnwrap(NSBitmapImageRep(data: bytes))
        XCTAssertEqual(bitmap.pixelsWide, 2400)
        XCTAssertEqual(bitmap.pixelsHigh, 2268)
        var hasRoute = false
        for i in stride(from: 0, to: bitmap.pixelsWide, by: 2) {
            let color = bitmap.colorAt(x: i, y: 960)?.usingColorSpace(.deviceRGB)
            if let color, color.greenComponent > 0.65 { hasRoute = true; break }
        }
        XCTAssertTrue(hasRoute)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = directory.appendingPathComponent("route.fit")
        let destination = directory.appendingPathComponent("route.png")
        let original = try FITFixture.file([FITFixture.session()])
        try original.write(to: source)
        XCTAssertThrowsError(try RouteFrameStage.write(bytes, to: source, source: source))
        try RouteFrameStage.write(bytes, to: destination, source: source)
        XCTAssertEqual(try Data(contentsOf: destination), bytes)
        XCTAssertEqual(try Data(contentsOf: source), original)

        let resized = expectation(description: "Wide overview")
        resized.assertForOverFulfill = false
        map.onState = { if $0 == "rendered" { resized.fulfill() } }
        window.setContentSize(NSSize(width: 640, height: 360))
        map.layoutSubtreeIfNeeded()
        await fulfillment(of: [resized], timeout: 8)
        let wide = try await map.capture(size: FrameRatio.wide.pixels)
        XCTAssertEqual(wide.representations.first?.pixelsHigh, 1350)
    }
}
