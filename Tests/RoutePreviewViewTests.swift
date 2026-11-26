import AppKit
import XCTest

@MainActor
final class RoutePreviewViewTests: XCTestCase {
    func testMapChoicesRemainOnAppleWithoutConfiguration() {
        let resources = MapLibreResources(bundle: Bundle(for: NSObject.self))
        let map = RouteMapContainer(resources: resources)
        XCTAssertEqual(map.selectedStyle, .apple)
        XCTAssertEqual(map.selectedPitch, 0)
        let picker = map.controls.arrangedSubviews.compactMap { $0 as? NSPopUpButton }.first!
        XCTAssertEqual(picker.itemTitles, ["Apple Maps", "Relief", "Blackbird", "Satellite"])
        XCTAssertFalse(picker.item(at: 1)!.isEnabled)
        XCTAssertFalse(picker.item(at: 2)!.isEnabled)
        XCTAssertFalse(picker.item(at: 3)!.isEnabled)
        map.select(.blackbird)
        XCTAssertEqual(map.selectedStyle, .apple)
        map.reset()
        XCTAssertFalse(picker.isEnabled)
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
