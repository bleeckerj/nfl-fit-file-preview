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
    func testStoryIncludesSelectedDetailsInsideThePNG() throws {
        let route = RouteSummary(filename: "example.fit", segments: [], date: nil, distanceMeters: 1500,
                                 durationSeconds: 90, durationIsElapsed: true)
        let settings = FrameSettingsView(frame: NSRect(x: 0, y: 0, width: 221, height: 450))
        settings.display(RouteFrame(route))
        settings.ratio.selectedSegment = try XCTUnwrap(FrameRatio.allCases.firstIndex(of: .story))
        XCTAssertTrue(settings.ratio.sendAction(settings.ratio.action, to: settings.ratio.target))
        let story = try XCTUnwrap(settings.settings)
        XCTAssertFalse(story.lockView)
        XCTAssertEqual(settings.sizing.selectedSegment, 1)
        XCTAssertTrue(settings.save.title.contains("1080 × 1920 px"))
        XCTAssertGreaterThan(story.footerHeight, 0)
        let image = NSImage(size: story.viewSize, flipped: false) { rect in
            NSColor.white.setFill()
            rect.fill()
            return true
        }
        let png = try XCTUnwrap(NSBitmapImageRep(data: FrameDrawing.png(story, map: image)))
        XCTAssertEqual(png.pixelsWide, 1080)
        XCTAssertEqual(png.pixelsHigh, 1920)
        try assertToolNameInFooter(png)
        settings.sizing.selectedSegment = 0
        XCTAssertTrue(settings.sizing.sendAction(settings.sizing.action, to: settings.sizing.target))
        XCTAssertEqual(settings.settings?.viewSize, CGSize(width: 1080, height: 1920))
        XCTAssertGreaterThan(try XCTUnwrap(settings.settings?.outputSize.height), 1920)
    }

    private func assertToolNameInFooter(_ bitmap: NSBitmapImageRep) throws {
        let width = bitmap.pixelsWide
        let scale = CGFloat(width) / 1200
        let bottom = bitmap.pixelsHigh
        let top = bottom - Int(32 * scale)
        func hasInk(_ x: Int, _ y: Int) -> Bool {
            (bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB)?.greenComponent ?? 0) > 0.38
        }
        let columns = (0..<width).filter { x in (top..<bottom).contains { hasInk(x, $0) } }
        let first = try XCTUnwrap(columns.first)
        let last = try XCTUnwrap(columns.last)
        let expected = ("FIT File Preview" as NSString).size(withAttributes: [
            .font: NSFont.systemFont(ofSize: 22, weight: .semibold)
        ]).width
        XCTAssertEqual(CGFloat(width - last - 1), 36 * scale, accuracy: 1)
        XCTAssertEqual(CGFloat(last - first + 1), expected * scale, accuracy: 4 * scale)
        XCTAssertFalse((0..<width).contains { hasInk($0, top) }, "Keep the name clear of the ride details")
    }

    func testQuickLookNameEditor() async throws {
        let rect = NSRect(x: 0, y: 0, width: 600, height: 480)
        let window = NSWindow(contentRect: rect, styleMask: .titled, backing: .buffered, defer: false)
        let settings = FrameSettingsView(frame: NSRect(x: 363, y: 0, width: 221, height: rect.height))
        window.contentView?.addSubview(settings)
        window.alphaValue = 0
        window.orderFront(nil)
        defer { settings.name.dismissEditor(); window.orderOut(nil); window.contentView = nil }
        let route = RouteSummary(filename: "3317332103.fit", segments: [], date: nil, distanceMeters: nil,
                                 durationSeconds: nil, durationIsElapsed: false)
        settings.display(RouteFrame(route))
        settings.layoutSubtreeIfNeeded()
        let name = settings.name
        name.useQuickLookEditor()
        XCTAssertFalse(name.acceptsFirstResponder)
        let original = name.frame
        for cancel in [true, false] {
            let shown = expectation(forNotification: NSPopover.didShowNotification, object: nil)
            XCTAssertTrue(name.accessibilityPerformPress())
            let popover = try XCTUnwrap(name.popover)
            await fulfillment(of: [shown], timeout: 2)
            let view = try XCTUnwrap(popover.contentViewController?.view)
            let input = try XCTUnwrap(view.subviews.compactMap { $0 as? NSTextField }.first)
            XCTAssertEqual(input.frame.minX, view.bounds.maxX - input.frame.maxX, accuracy: 1)
            let editor = try XCTUnwrap(input.currentEditor() as? NSTextView)
            XCTAssertEqual(editor.selectedRange(), NSRange(location: 0, length: 10))
            editor.insertText("Coast Ride", replacementRange: editor.selectedRange())
            XCTAssertEqual(settings.settings?.value(.name), "Coast Ride")
            XCTAssertEqual(name.frame, original)
            editor.doCommand(by: cancel ? #selector(NSResponder.cancelOperation(_:)) : #selector(NSResponder.insertNewline(_:)))
            XCTAssertNil(name.popover)
            XCTAssertEqual(name.stringValue, cancel ? "3317332103" : "Coast Ride")
            XCTAssertEqual(settings.settings?.name, name.stringValue)
        }
    }

    func testNameEditsUpdateTheImageWithoutMovingControls() throws {
        let route = RouteSummary(filename: "3317332103.fit", segments: [], date: nil, distanceMeters: 1500,
                                 durationSeconds: 90, durationIsElapsed: true)
        for width: CGFloat in [221, 254] {
            let rect = NSRect(x: 0, y: 0, width: width, height: 490)
            let window = NSWindow(contentRect: rect, styleMask: .titled, backing: .buffered, defer: false)
            let settings = FrameSettingsView(frame: rect)
            window.contentView = settings
            defer { window.contentView = nil }
            settings.display(RouteFrame(route))
            settings.layoutSubtreeIfNeeded()
            let field = settings.name
            let original = field.frame
            let save = settings.save.frame
            var title: String?
            settings.onChange = { title = $0.value(.name) }
            XCTAssertTrue(window.makeFirstResponder(field))
            let editor = try XCTUnwrap(field.currentEditor() as? NSTextView)
            XCTAssertEqual(editor.string, "3317332103")
            editor.selectAll(nil)
            editor.insertText("Coast", replacementRange: editor.selectedRange())
            XCTAssertEqual(title, "Coast")
            editor.insertText(" Ride", replacementRange: editor.selectedRange())
            XCTAssertEqual(title, "Coast Ride")
            XCTAssertTrue(window.firstResponder === editor)
            XCTAssertTrue(window.makeFirstResponder(nil))
            settings.units.selectedSegment = 1
            XCTAssertTrue(settings.units.sendAction(settings.units.action, to: settings.units.target))
            settings.layoutSubtreeIfNeeded()
            XCTAssertEqual(settings.settings?.name, "Coast Ride")
            XCTAssertEqual(field.stringValue, "Coast Ride")
            XCTAssertEqual(field.frame, original)
            XCTAssertEqual(field.frame.maxX, settings.ratio.frame.maxX, accuracy: 1)
            XCTAssertEqual(settings.save.frame, save)
        }
    }

    func testRotatedTerrainCapture() async throws {
        let config = WKWebViewConfiguration()
        let source = """
        const tile = document.createElement('canvas');
        tile.width = tile.height = 512;
        const c = tile.getContext('2d');
        c.fillStyle = '#810000';
        c.fillRect(0, 0, 512, 512);
        const bytes = new Promise(resolve => tile.toBlob(resolve, 'image/png'));
        // One OpenMapTiles place point at the center of this test route.
        const place = 'Gj94AgoFcGxhY2USDxIEAAABARgBIgUJxB3AJxoEbmFtZRoFY2xhc3MiCwoJVGVzdCBUb3duIgYKBHRvd24ogCA=';
        window.fetch = async url => {
          if (url.endsWith('/planet')) return Response.json({
            tiles: ['https://tiles.openfreemap.org/planet/test/{z}/{x}/{y}.pbf'], maxzoom: 14
          });
          if (url.endsWith('.pbf')) return new Response(Uint8Array.from(atob(place), c => c.charCodeAt(0)));
          return new Response(await bytes);
        };
        """
        config.userContentController.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let map = MapLibreRouteMapView(configuration: config, rendersTerrain: true)
        map.terrainBackground = .void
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
        let web = try XCTUnwrap(map.subviews.compactMap { $0 as? WKWebView }.first)
        let visible = try await web.evaluateJavaScript("window.routeTerrain.diagnostics().visibleNames")
        XCTAssertEqual(visible as? Int, 1)
        map.setPlaceNames(false)
        let plain = try await map.capture(size: size)
        let hidden = try await web.evaluateJavaScript("window.routeTerrain.diagnostics().placeNames")
        XCTAssertEqual(hidden as? Bool, false)
        // Compare the model's center, excluding the provider credit at the bottom.
        let labeled = try XCTUnwrap(NSBitmapImageRep(data: try XCTUnwrap(first.tiffRepresentation)))
        let unlabeled = try XCTUnwrap(NSBitmapImageRep(data: try XCTUnwrap(plain.tiffRepresentation)))
        var changedPixels = 0
        for y in stride(from: 850, to: 1500, by: 4) {
            for x in stride(from: 680, to: 1240, by: 4) {
                if labeled.colorAt(x: x, y: y) != unlabeled.colorAt(x: x, y: y) { changedPixels += 1 }
            }
        }
        XCTAssertGreaterThan(changedPixels, 100)
        map.setPlaceNames(true)
        web.scrollWheel(with: try cameraScroll(-3, flags: .maskControl))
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
        map.trace = RouteTrace(width: 9, color: .magenta)
        map.setTerrainSurface(.relief)
        let updated = try await map.capture(size: size)
        let changed = try XCTUnwrap(NSBitmapImageRep(data: try XCTUnwrap(updated.tiffRepresentation)))
        var magentaPixels = 0
        for y in stride(from: 500, to: 1900, by: 6) {
            for x in stride(from: 200, to: 1700, by: 6) {
                if isMagenta(changed, x: x, y: y) { magentaPixels += 1 }
            }
        }
        XCTAssertGreaterThan(magentaPixels, cyanPixels * 2)
    }

    private func isMagenta(_ bitmap: NSBitmapImageRep, x: Int, y: Int) -> Bool {
        guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }
        return color.redComponent > 0.8 && color.greenComponent < 0.35 && color.blueComponent > 0.8
    }

    func testPreviewModesAndControlAlignment() throws {
        let point = RouteCoordinate(latitude: 34, longitude: -118)!
        var summary = RouteSummary(filename: "example.fit", segments: [[point, point]], date: Date(),
            distanceMeters: 1200, durationSeconds: 0, durationIsElapsed: true)
        summary.metadata.name = String(repeating: "Long route ", count: 36)
        summary.metadata.device = "Device"
        for size in [NSSize(width: 600, height: 480), NSSize(width: 720, height: 530),
                     NSSize(width: 900, height: 620), NSSize(width: 1200, height: 800)] {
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
            let trace = settings.trace
            XCTAssertFalse(trace.isHidden)
            XCTAssertEqual(trace.frame.minX, settings.units.frame.minX, accuracy: 1)
            XCTAssertEqual(trace.frame.maxX, original.maxX, accuracy: 1)
            XCTAssertEqual(trace.well.frame.maxX, trace.bounds.maxX, accuracy: 1)
            XCTAssertEqual(trace.slider.frame.midY, trace.well.frame.midY, accuracy: 1)
            XCTAssertGreaterThan(trace.slider.frame.width, 70)
            XCTAssertGreaterThan(trace.frame.minY, settings.units.frame.maxY)
            XCTAssertGreaterThan(original.minY - trace.frame.maxY, 23)
            let row = trace.frame
            trace.slider.doubleValue = 7.5
            trace.slider.sendAction(trace.slider.action, to: trace.slider.target)
            trace.well.color = .magenta
            trace.well.sendAction(trace.well.action, to: trace.well.target)
            XCTAssertEqual(stage.map.trace.width, 7.5)
            XCTAssertEqual(stage.map.trace.stroke(for: .apple).webValue["color"] as? String, "#ff00ff")
            for ratio in FrameRatio.allCases.indices {
                settings.ratio.selectedSegment = ratio
                settings.ratio.sendAction(settings.ratio.action, to: settings.ratio.target)
                preview.layoutSubtreeIfNeeded()
                let model = try XCTUnwrap(settings.settings)
                if model.ratio == .story {
                    XCTAssertFalse(model.lockView)
                    XCTAssertEqual(model.outputSize, CGSize(width: 1080, height: 1920))
                    XCTAssertEqual(settings.ratio.frame.minX, settings.sizing.frame.minX, accuracy: 1)
                    XCTAssertEqual(settings.ratio.frame.maxX, settings.sizing.frame.maxX, accuracy: 1)
                }
                XCTAssertEqual(stage.map.frame.width, stage.map.frame.height * model.viewSize.width / model.viewSize.height, accuracy: 1)
                XCTAssertGreaterThan(stage.map.frame.width, 120)
                XCTAssertEqual(settings.save.frame, original)
                XCTAssertEqual(trace.frame, row)
                XCTAssertEqual(trace.slider.doubleValue, 7.5)
                XCTAssertEqual(settings.save.frame.maxX, settings.ratio.frame.maxX, accuracy: 1)
                XCTAssertLessThan(settings.units.frame.maxY, settings.save.frame.minY)
            }
            preview.toggleFrame()
            preview.layoutSubtreeIfNeeded()
            XCTAssertFalse(stage.editing)
            XCTAssertEqual(stage.map.trace.width, 7.5)
            XCTAssertEqual(stage.map.frame, stage.bounds)
            preview.loading(filename: "next.fit")
            XCTAssertEqual(stage.map.trace, RouteTrace())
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
        try assertToolNameInFooter(bitmap)
        var hasRoute = false
        for i in stride(from: 0, to: bitmap.pixelsWide, by: 2) {
            let color = bitmap.colorAt(x: i, y: 960)?.usingColorSpace(.deviceRGB)
            if let color, color.greenComponent > 0.65 { hasRoute = true; break }
        }
        XCTAssertTrue(hasRoute)
        for width in [2.0, 9.0] {
            map.trace = RouteTrace(width: width, color: .magenta)
            let styled = try await map.capture(size: frame.viewSize)
            let pixels = try XCTUnwrap(NSBitmapImageRep(data: try XCTUnwrap(styled.tiffRepresentation)))
            let magenta = (0..<pixels.pixelsWide).filter { isMagenta(pixels, x: $0, y: pixels.pixelsHigh / 2) }
            let scale = Double(pixels.pixelsWide) / map.bounds.width
            XCTAssertEqual(Double(magenta.count) / scale, width, accuracy: 0.6)
        }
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
        let web = try XCTUnwrap(map.subviews.compactMap { $0 as? WKWebView }.first)
        for width in [640, 295] {
            window.setContentSize(NSSize(width: width, height: 368))
            map.layoutSubtreeIfNeeded()
            try await checkCredits(web, width: width)
        }
    }

    private func checkCredits(_ web: WKWebView, width: Int) async throws {
        let result = try await web.callAsyncJavaScript("""
            const panel = document.querySelector('#map .maplibregl-ctrl-attrib');
            panel.classList.remove('maplibregl-attrib-empty');
            panel.open = true;
            const inner = panel.querySelector('.maplibregl-ctrl-attrib-inner');
            inner.innerHTML = '<a href="#" tabindex="0">© Mapterhorn</a> | OpenFreeMap © OpenMapTiles Data from OpenStreetMap';
            const size = () => {
              const box = panel.getBoundingClientRect();
              return [box.width, box.height, Number(getComputedStyle(panel).scale), innerWidth - box.right];
            };
            const small = size();
            // An offscreen window cannot activate :focus-within. Measure the unscaled control in place.
            panel.style.scale = '1';
            const full = size();
            panel.style.removeProperty('scale');
            return [small, full, size()];
            """, arguments: [:], in: nil, contentWorld: .page)
        let measurements = try XCTUnwrap(result as? [[Double]])
        let small = measurements[0], full = measurements[1]
        print("Credit sizes at \(width) px: \(measurements)")
        XCTAssertGreaterThan(small[0], 0)
        XCTAssertGreaterThan(small[1], 0)
        XCTAssertEqual(small[0], full[0] * 0.3, accuracy: 1)
        XCTAssertEqual(small[1], full[1] * 0.3, accuracy: 1)
        XCTAssertEqual(small[2], 0.3, accuracy: 0.01)
        XCTAssertEqual(small[3], 0, accuracy: 1)
        XCTAssertEqual(small, measurements[2])
    }
}
