import AppKit
import XCTest

@MainActor
final class RoutePreviewViewTests: XCTestCase {
    func testTerrainBackgroundPreference() throws {
        let suite = "FITPreviewTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let picker = TerrainBackgroundPicker(defaults: defaults)
        XCTAssertEqual(picker.itemTitles, ["Void", "Clouds", "Stars"])
        XCTAssertEqual(picker.background, .clouds)
        var applied: TerrainBackground?
        picker.onChange = { applied = $0 }
        for choice in TerrainBackground.allCases {
            picker.selectItem(withTitle: choice.rawValue.capitalized)
            XCTAssertTrue(picker.sendAction(picker.action, to: picker.target))
            XCTAssertEqual(applied, choice)
            XCTAssertEqual(TerrainBackgroundPicker(defaults: defaults).background, choice)
        }
        defaults.set("unknown", forKey: TerrainBackground.preferenceKey)
        XCTAssertEqual(TerrainBackgroundPicker(defaults: defaults).background, .clouds)
    }

    func testTerrainControlLayout() throws {
        let map = RouteMapContainer()
        let controls = map.controls
        let row = try XCTUnwrap(controls.arrangedSubviews.last as? NSStackView)
        let background = try XCTUnwrap(descendants(row).compactMap { $0 as? TerrainBackgroundPicker }.first)
        let surface = try XCTUnwrap(descendants(row).compactMap { $0 as? NSPopUpButton }.first)
        let height = try XCTUnwrap(descendants(row).compactMap { $0 as? NSSlider }.first)
        let names = try XCTUnwrap(descendants(row).compactMap { $0 as? NSButton }.first { $0.title == "Place Names" })
        let mapNames = try XCTUnwrap(descendants(controls.arrangedSubviews[1]).compactMap { $0 as? NSButton }
            .first { $0.title == "Place Names" })
        XCTAssertEqual(names.state, .on)
        names.performClick(nil)
        XCTAssertEqual(mapNames.state, .off)
        mapNames.performClick(nil)
        XCTAssertEqual(names.state, .on)
        let heightLabel = try XCTUnwrap(descendants(row).compactMap { $0 as? NSTextField }
            .first { $0.stringValue.hasPrefix("Height") })
        XCTAssertTrue(row.isHidden)
        controls.arrangedSubviews.first?.isHidden = true
        row.isHidden = false
        func box(_ view: NSView) -> NSRect { view.convert(view.bounds, to: row) }
        for width in [900, 716, 676, 600, 420, 360, 900] {
            map.setFrameSize(NSSize(width: width, height: 300))
            controls.setFrameSize(controls.fittingSize)
            controls.layoutSubtreeIfNeeded()
            let start = box(height)
            let menu = box(background)
            let checkbox = box(names)
            XCTAssertGreaterThan(checkbox.minX, start.maxX)
            XCTAssertEqual(checkbox.midY, start.midY, accuracy: 1)
            for title in background.itemTitles {
                background.selectItem(withTitle: title)
                names.state = names.state == .on ? .off : .on
                controls.layoutSubtreeIfNeeded()
                XCTAssertLessThanOrEqual(controls.fittingSize.width, CGFloat(width - 40))
                XCTAssertEqual(box(background).minX, menu.minX, accuracy: 1)
                XCTAssertEqual(box(background).width, menu.width, accuracy: 1)
                XCTAssertEqual(box(height).minX, start.minX, accuracy: 1)
                XCTAssertEqual(box(surface).midY, box(background).midY, accuracy: 1)
                XCTAssertEqual(box(names).minX, checkbox.minX, accuracy: 1)
                if width < 676 {
                    let textStart = box(heightLabel).minX + heightLabel.alignmentRectInsets.left
                    XCTAssertEqual(box(surface).minX, textStart, accuracy: 1)
                    XCTAssertFalse(box(surface).intersects(box(heightLabel)))
                } else {
                    XCTAssertEqual(box(surface).midY, box(height).midY, accuracy: 1)
                }
            }
        }
    }

    private func mapResources() throws -> MapLibreResources {
        let store = MapboxStore(vault: TestMapboxVault(), preferences: nil)
        try store.saveVerified("pk." + UUID().uuidString, at: Date())
        return MapLibreResources(credentials: store)
    }

    func testMapHeightAndCameraLayout() throws {
        let map = RouteMapContainer(resources: try mapResources())
        let controls = map.controls
        let point = try XCTUnwrap(RouteCoordinate(latitude: 34, longitude: -118))
        map.select(.blackbird)
        map.display(RouteSummary(filename: "test.fit", segments: [[point, point]], date: nil,
                                 distanceMeters: nil, durationSeconds: nil, durationIsElapsed: false))
        defer { map.reset() }
        let camera = try XCTUnwrap(controls.arrangedSubviews[1] as? NSStackView)
        let height = try XCTUnwrap(descendants(camera).compactMap { $0 as? HeightControl }.first)
        let slider = try XCTUnwrap(descendants(height).compactMap { $0 as? NSSlider }.first)
        let label = try XCTUnwrap(descendants(height).compactMap { $0 as? NSTextField }.first)
        let tilt = try XCTUnwrap(descendants(camera).compactMap { $0 as? NSSlider }.first { $0 !== slider })
        let renderer = try XCTUnwrap(map.subviews.compactMap { $0 as? MapLibreRouteMapView }.first)
        XCTAssertEqual(slider.doubleValue, 1)
        XCTAssertFalse(slider.isHiddenOrHasHiddenAncestor)
        map.select(.satellite)
        XCTAssertEqual(slider.doubleValue, 1.15)
        XCTAssertEqual(label.stringValue, "Height 1.15×")
        XCTAssertEqual(renderer.mapHeight, 1.15)
        map.select(.relief)
        XCTAssertEqual(slider.doubleValue, 1)
        func box(_ view: NSView) -> NSRect { view.convert(view.bounds, to: controls) }
        for width in [900, 750, 716, 600, 480, 420, 360, 900] {
            map.setFrameSize(NSSize(width: width, height: 400))
            controls.setFrameSize(controls.fittingSize)
            controls.layoutSubtreeIfNeeded()
            let start = box(slider)
            let buttons = box(camera.arrangedSubviews[1])
            XCTAssertLessThanOrEqual(controls.fittingSize.width, CGFloat(width - 40))
            XCTAssertEqual(box(tilt).midY, start.midY, accuracy: 1)
            XCTAssertEqual(box(tilt).width, start.width, accuracy: 1)
            XCTAssertFalse(start.intersects(buttons))
            for value in [1.0, 2.36, 3.0] {
                slider.doubleValue = value
                XCTAssertTrue(slider.sendAction(slider.action, to: slider.target))
                controls.layoutSubtreeIfNeeded()
                let rounded = (value * 10).rounded() / 10
                XCTAssertEqual(renderer.mapHeight, rounded)
                XCTAssertEqual(label.stringValue, String(format: "Height %.1f×", rounded))
                XCTAssertEqual(box(slider).minX, start.minX, accuracy: 1)
                XCTAssertEqual(box(camera.arrangedSubviews[1]).minX, buttons.minX, accuracy: 1)
            }
        }
        map.select(.apple)
        XCTAssertFalse(slider.isHiddenOrHasHiddenAncestor)
        XCTAssertFalse(slider.isEnabled)
        XCTAssertFalse(tilt.isHiddenOrHasHiddenAncestor)
        let apple = try XCTUnwrap(map.subviews.compactMap { $0 as? RouteMapView }.first)
        let rotation = try XCTUnwrap(descendants(camera).compactMap { $0 as? NSSegmentedControl }.first)
        XCTAssertFalse(rotation.isHiddenOrHasHiddenAncestor)
        tilt.integerValue = 40
        XCTAssertTrue(tilt.sendAction(tilt.action, to: tilt.target))
        XCTAssertEqual(apple.pitch, 40)
        // A momentary segment is selected only during an actual click.
        rotation.trackingMode = .selectOne
        for (segment, heading) in [(0, 345.0), (1, 0.0), (1, 15.0)] {
            rotation.selectedSegment = segment
            XCTAssertTrue(rotation.sendAction(rotation.action, to: rotation.target))
            XCTAssertEqual(apple.heading, heading)
        }
        rotation.trackingMode = .momentary
        map.fitRoute()
        XCTAssertEqual(apple.heading, 0)
        XCTAssertEqual(apple.pitch, 0)
        XCTAssertEqual(tilt.integerValue, 0)
        XCTAssertEqual(slider.doubleValue, 1)
        map.select(.blackbird)
        XCTAssertTrue(slider.isEnabled)
        XCTAssertEqual(renderer.mapHeight, 3)
        slider.doubleValue = 2.3
        XCTAssertTrue(slider.sendAction(slider.action, to: slider.target))
        map.select(.satellite)
        XCTAssertEqual(renderer.mapHeight, 2.3)
        slider.doubleValue = 1.7
        XCTAssertTrue(slider.sendAction(slider.action, to: slider.target))
        map.select(.relief)
        XCTAssertEqual(renderer.mapHeight, 1.7)
        map.reset()
        XCTAssertEqual(slider.doubleValue, 1)
    }

    func testMapToolbarInPreviewAndFrameEditor() throws {
        for (style, width) in [(RouteMapStyle.blackbird, 1080), (.blackbird, 420), (.satellite, 900),
                               (.satellite, 420), (.relief, 900), (.relief, 716), (.relief, 600), (.relief, 420)] {
            let view = RoutePreviewView(frame: NSRect(x: 0, y: 0, width: width, height: 740), resources: try mapResources())
            let window = NSWindow(contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = view
            let map = try XCTUnwrap(descendants(view).compactMap { $0 as? RouteMapContainer }.first)
            let a = try XCTUnwrap(RouteCoordinate(latitude: 34, longitude: -118))
            let b = try XCTUnwrap(RouteCoordinate(latitude: 34.1, longitude: -118.1))
            var route = RouteSummary(filename: "long-route-name-for-the-preview.fit", segments: [[a, b]],
                date: nil, distanceMeters: 50000, durationSeconds: 10000, durationIsElapsed: false)
            var samples = RouteProfileBuilder()
            samples.append(a, date: nil, altitude: 100)
            samples.append(b, date: nil, altitude: 150)
            route.profile = samples.samples
            view.display(route)
            map.select(style)
            XCTAssertEqual(map.selectedStyle, style)
            let bar = map.controls
            let camera = try XCTUnwrap(bar.arrangedSubviews[1] as? NSStackView)
            let height = try XCTUnwrap(descendants(camera).compactMap { $0 as? HeightControl }.first)
            let slider = try XCTUnwrap(descendants(height).compactMap { $0 as? NSSlider }.first)
            let actionsRow = try XCTUnwrap(camera.arrangedSubviews[1] as? NSStackView)
            let arrows = try XCTUnwrap(actionsRow.arrangedSubviews.first as? NSSegmentedControl)
            let orbit = try XCTUnwrap(actionsRow.arrangedSubviews.last as? NSButton)
            let renderer = try XCTUnwrap(map.subviews.compactMap { $0 as? MapLibreRouteMapView }.first)
            let plot = try XCTUnwrap(descendants(view).compactMap { $0 as? ActivityChartPlot }.first)
            func frame(_ item: NSView) -> NSRect { item.convert(item.bounds, to: view) }
            view.layoutSubtreeIfNeeded()
            XCTAssertTrue(orbit.isHidden)
            XCTAssertFalse(slider.isHiddenOrHasHiddenAncestor)
            XCTAssertTrue(slider.isEnabled)
            let rotation = frame(arrows)
            let point = plot.convert(NSPoint(x: plot.bounds.width / 4, y: plot.bounds.midY), to: nil)
            let click = try XCTUnwrap(NSEvent.mouseEvent(with: .leftMouseDown, location: point, modifierFlags: [],
                timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
            plot.mouseDown(with: click)
            view.layoutSubtreeIfNeeded()
            XCTAssertEqual(frame(arrows).minX, rotation.minX, accuracy: 1)
            XCTAssertEqual(frame(arrows).midY, rotation.midY, accuracy: 1)
            for editing in [false, true] {
                if editing { view.toggleFrame() }
                view.layoutSubtreeIfNeeded()
                let before = frame(slider)
                XCTAssertFalse(arrows.isHiddenOrHasHiddenAncestor)
                XCTAssertFalse(orbit.isHiddenOrHasHiddenAncestor)
                XCTAssertNil(renderer.orbitPoint)
                XCTAssertLessThanOrEqual(frame(orbit).maxX, view.bounds.maxX - 19)
                orbit.performClick(nil)
                XCTAssertEqual(renderer.orbitPoint, a)
                map.fitRoute()
                XCTAssertNil(renderer.orbitPoint)
                XCTAssertFalse(slider.isHiddenOrHasHiddenAncestor)
                slider.doubleValue = editing ? 2.4 : 1.7
                XCTAssertTrue(slider.sendAction(slider.action, to: slider.target))
                XCTAssertEqual(renderer.mapHeight, editing ? 2.4 : 1.7)
                view.layoutSubtreeIfNeeded()
                XCTAssertEqual(frame(bar).minX, 20, accuracy: 1)
                XCTAssertLessThanOrEqual(frame(bar).maxX, view.bounds.maxX - 19)
                XCTAssertGreaterThanOrEqual(frame(bar).minY, frame(map).maxY)
                XCTAssertGreaterThanOrEqual(frame(height).width, height.fittingSize.width - 1)
                window.makeFirstResponder(slider)
                view.layoutSubtreeIfNeeded()
                XCTAssertEqual(frame(slider).minX, before.minX, accuracy: 1)
                XCTAssertEqual(frame(slider).midY, before.midY, accuracy: 1)
                let actions = frame(camera.arrangedSubviews[1])
                if width >= 716 {
                    XCTAssertEqual(actions.midY, before.midY, accuracy: 1)
                } else {
                    XCTAssertEqual(actions.minX, frame(camera.arrangedSubviews[0]).minX, accuracy: 1)
                    XCTAssertLessThan(actions.maxY, before.minY)
                }
            }
            map.reset()
            window.contentView = nil
        }
    }

    func testMapChoicesRemainOnAppleWithoutConfiguration() {
        let resources = MapLibreResources(bundle: Bundle(for: NSObject.self))
        let map = RouteMapContainer(resources: resources)
        XCTAssertEqual(map.selectedStyle, .apple)
        XCTAssertEqual(map.selectedPitch, 0)
        let picker = map.controls.arrangedSubviews.compactMap { $0 as? NSPopUpButton }.first!
        XCTAssertEqual(Array(picker.itemTitles.prefix(4)), ["Apple Maps", "Relief", "Blackbird", "Satellite"])
        XCTAssertTrue(picker.item(at: 4)!.isSeparatorItem)
        XCTAssertEqual(picker.lastItem?.title, "Mapbox Settings…")
        XCTAssertFalse(picker.item(at: 1)!.isEnabled)
        XCTAssertFalse(picker.item(at: 2)!.isEnabled)
        XCTAssertFalse(picker.item(at: 3)!.isEnabled)
        map.select(.blackbird)
        XCTAssertEqual(map.selectedStyle, .apple)
        map.reset()
        XCTAssertFalse(picker.isEnabled)
    }

    func testPreviewNameBelowMap() throws {
        let start = try XCTUnwrap(RouteCoordinate(latitude: 34, longitude: -118))
        let end = try XCTUnwrap(RouteCoordinate(latitude: 34.1, longitude: -118.1))
        var samples = RouteProfileBuilder()
        samples.append(start, date: nil, altitude: 100)
        samples.append(end, date: nil, altitude: 1500, power: 1250, heartRate: 165)
        for size in [NSSize(width: 900, height: 620), NSSize(width: 720, height: 530), NSSize(width: 420, height: 560)] {
            let view = RoutePreviewView(frame: NSRect(origin: .zero, size: size))
            let window = NSWindow(contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = view
            defer { window.contentView = nil }
            var route = RouteSummary(filename: "long-route-name-for-the-preview.gpx", segments: [[start, end]],
                date: nil, distanceMeters: 14500, durationSeconds: 5000, durationIsElapsed: true)
            route.metadata.name = "Gravel Mob"
            route.metadata.descriptions = [String(repeating: "A long description. ", count: 50)]
            view.display(route)
            view.layoutSubtreeIfNeeded()
            let map = try XCTUnwrap(descendants(view).compactMap { $0 as? RouteMapContainer }.first)
            let chart = try XCTUnwrap(descendants(view).compactMap { $0 as? ActivityChartView }.first)
            let name = try XCTUnwrap(descendants(chart).compactMap { $0 as? NSTextField }.first { $0.stringValue == "FIT File Preview" })
            let plot = try XCTUnwrap(descendants(chart).compactMap { $0 as? ActivityChartPlot }.first)
            let picker = try XCTUnwrap(descendants(chart).compactMap { $0 as? NSPopUpButton }.first)
            func box(_ item: NSView) -> NSRect { item.convert(item.bounds, to: view) }
            func checkName() {
                view.layoutSubtreeIfNeeded()
                XCTAssertFalse(name.isHiddenOrHasHiddenAncestor)
                XCTAssertGreaterThanOrEqual(name.font?.pointSize ?? 0, 15)
                XCTAssertGreaterThanOrEqual(name.bounds.width, name.intrinsicContentSize.width - 1)
                let text = name.alignmentRect(forFrame: box(name))
                XCTAssertEqual(text.maxX, box(map).maxX - 16, accuracy: 1)
                XCTAssertEqual(box(chart).maxY, box(map).minY, accuracy: 1)
                XCTAssertLessThan(box(name).maxY, box(map).minY)
                XCTAssertGreaterThanOrEqual(box(name).minY, box(chart).minY)
            }
            checkName()
            XCTAssertTrue(plot.isHidden)
            XCTAssertTrue(picker.isHidden)
            XCTAssertEqual(chart.bounds.height, 30, accuracy: 1)

            route.profile = samples.samples
            view.display(route)
            checkName()
            XCTAssertFalse(plot.isHidden)
            XCTAssertEqual(box(name).midY, box(picker).midY, accuracy: 1)
            let bitmap = try XCTUnwrap(name.bitmapImageRepForCachingDisplay(in: name.bounds))
            name.cacheDisplay(in: name.bounds, to: bitmap)
            let scale = CGFloat(bitmap.pixelsWide) / name.bounds.width
            let ink = (0..<bitmap.pixelsWide).filter { x in
                (0..<bitmap.pixelsHigh).contains { y in
                    (bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.5
                }
            }
            let inkRight = box(name).minX + CGFloat(try XCTUnwrap(ink.last) + 1) / scale
            XCTAssertEqual(inkRight, box(map).maxX - 16, accuracy: 1)
            let initial = box(name)
            window.makeFirstResponder(plot)
            plot.onSelect?(1)
            checkName()
            XCTAssertEqual(box(name), initial)
            XCTAssertGreaterThan(box(name).minY, box(plot).maxY)

            let details = try XCTUnwrap(descendants(view).compactMap { $0 as? MetadataDetailsView }.first)
            let toggle = try XCTUnwrap(descendants(details).compactMap { $0 as? NSButton }.first)
            toggle.performClick(nil)
            checkName()
            XCTAssertEqual(toggle.title, "Hide details")
            XCTAssertGreaterThanOrEqual(box(chart).minY, box(details).maxY)
            toggle.performClick(nil)
            view.toggleFrame()
            XCTAssertTrue(name.isHiddenOrHasHiddenAncestor)
            view.toggleFrame()
            checkName()
            view.loading(filename: "next.fit")
            XCTAssertTrue(name.isHiddenOrHasHiddenAncestor)
            var indoor = RouteSummary(filename: "indoor.fit", segments: [], date: nil,
                distanceMeters: nil, durationSeconds: 60, durationIsElapsed: false)
            var trainer = RouteProfileBuilder()
            trainer.append(nil, date: Date(timeIntervalSince1970: 0), altitude: nil, power: 100)
            indoor.profile = trainer.samples
            view.display(indoor)
            XCTAssertFalse(chart.isHidden)
            XCTAssertTrue(name.isHiddenOrHasHiddenAncestor)
        }
    }

    func testDisclosureAndFileSwitchResetAtDifferentSizes() {
        for size in [NSSize(width: 900, height: 620), NSSize(width: 600, height: 480), NSSize(width: 1200, height: 800)] {
            let view = RoutePreviewView(frame: NSRect(origin: .zero, size: size))
            view.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                view.widthAnchor.constraint(equalToConstant: size.width),
                view.heightAnchor.constraint(equalToConstant: size.height)
            ])
            let point = RouteCoordinate(latitude: 34, longitude: -118)!
            var summary = RouteSummary(filename: "named.gpx", segments: [[point, point]], date: nil,
                                       distanceMeters: 1000, durationSeconds: 60, durationIsElapsed: true)
            summary.metadata.name = "Lake Loop"
            summary.metadata.descriptions = [String(repeating: "A long description. ", count: 100)]
            summary.metadata.elevation = RouteElevation(minimum: RouteMetric(0), maximum: RouteMetric(0),
                pointCount: 2, elevatedPointCount: 2,
                segments: [[ElevationPoint(distanceMeters: 0, elevationMeters: 0),
                            ElevationPoint(distanceMeters: 1000, elevationMeters: 0)]], distanceMeters: 1000)
            var samples = RouteProfileBuilder()
            samples.append(point, date: nil, altitude: 0)
            samples.append(point, date: nil, altitude: 0)
            summary.profile = samples.samples
            view.display(summary)
            view.layoutSubtreeIfNeeded()
            let details = descendants(view).compactMap { $0 as? MetadataDetailsView }.first!
            let button = descendants(details).compactMap { $0 as? NSButton }.first!
            let scroll = descendants(details).compactMap { $0 as? NSScrollView }.first!
            XCTAssertTrue(scroll.isHidden)
            button.performClick(nil)
            view.layoutSubtreeIfNeeded()
            XCTAssertFalse(scroll.isHidden)
            XCTAssertGreaterThan(scroll.frame.height, 0)
            XCTAssertLessThanOrEqual(scroll.frame.height, size.height * 0.28 + 1)
            let text = descendants(details).compactMap { $0 as? NSTextView }.first!
            text.layoutManager?.ensureLayout(for: text.textContainer!)
            XCTAssertGreaterThan(text.frame.width, 0)
            XCTAssertGreaterThan(text.frame.height, scroll.contentSize.height, "Long metadata must remain scrollable")
            XCTAssertTrue(text.isSelectable)
            let chart = descendants(view).compactMap { $0 as? ActivityChartView }.first!
            XCTAssertFalse(chart.isHidden)
            XCTAssertGreaterThan(chart.frame.width, 0)
            XCTAssertFalse(view.hasAmbiguousLayout)
            XCTAssertFalse(details.hasAmbiguousLayout)
            view.loading(filename: "next.fit")
            XCTAssertTrue(scroll.isHidden)
            XCTAssertTrue(chart.isHidden)
            XCTAssertTrue(descendants(details).compactMap { $0 as? NSTextView }.allSatisfy { $0.string.isEmpty })
            let indoor = RouteSummary(filename: "indoor.fit", segments: [], date: nil,
                distanceMeters: nil, durationSeconds: 60, durationIsElapsed: false,
                metadata: RouteMetadata(device: "Recorder"))
            view.display(indoor)
            XCTAssertFalse(details.isHidden)
            view.showError(FITPreviewError.malformed)
            XCTAssertTrue(details.isHidden)
            XCTAssertTrue(chart.isHidden)
        }
    }

    func testChartDrawsFlatAndBelowSeaLevelProfilesInBothAppearances() throws {
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            for values in [[0.0, 0, 0], [-20.0, -5, -15]] {
                let view = ActivityChartPlot(frame: NSRect(x: 0, y: 0, width: 600, height: 110))
                view.appearance = NSAppearance(named: appearance)
                var samples = RouteProfileBuilder()
                for (index, value) in values.enumerated() {
                    let point = RouteCoordinate(latitude: 34, longitude: -118 + Double(index) * 0.001)
                    samples.append(point, date: nil, altitude: value)
                }
                let data = ActivityChartData(samples: samples.samples, usesDistance: true)
                view.display(data.series(.elevation), metric: .elevation, extent: data.extent, usesDistance: true)
                let bitmap = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 600, pixelsHigh: 110,
                    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
                view.effectiveAppearance.performAsCurrentDrawingAppearance { view.draw(view.bounds) }
                NSGraphicsContext.restoreGraphicsState()
                var bluePixels = 0
                for x in stride(from: 80, to: 576, by: 2) {
                    for y in 24..<86 {
                        if let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB),
                           color.blueComponent > color.redComponent + 0.2,
                           color.blueComponent > color.greenComponent + 0.1 { bluePixels += 1 }
                    }
                }
                XCTAssertGreaterThan(bluePixels, 10, "The profile line should render in each appearance")
            }
        }
    }

    private func descendants(_ view: NSView) -> [NSView] {
        view.subviews.flatMap { [$0] + descendants($0) }
    }
}
