import AppKit
import XCTest

@MainActor
final class RouteOpenButtonTests: XCTestCase {
    private func descendants(_ view: NSView) -> [NSView] {
        view.subviews.flatMap { [$0] + descendants($0) }
    }

    func testOpenActionAndCameraLayout() throws {
        let rect = NSRect(x: 0, y: 0, width: 900, height: 620)
        XCTAssertFalse(descendants(RoutePreviewView(frame: rect)).contains { $0 is RouteOpenButton })
        var files = [URL]()
        var complete: ((Bool) -> Void)?
        let view = RoutePreviewView(frame: rect, openRoute: { file, finish in
            files.append(file)
            complete = finish
        })
        let panel = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.contentView = view
        defer { panel.contentView = nil }
        let point = try XCTUnwrap(RouteCoordinate(latitude: 40.78, longitude: -73.97))
        var route = RouteSummary(filename: "ride.gpx", segments: [[point, point]], date: nil,
                                 distanceMeters: 45000, durationSeconds: 5600, durationIsElapsed: true)
        route.metadata.name = String(repeating: "A long ride name ", count: 12)
        let first = URL(fileURLWithPath: "/one/ride.gpx")
        let second = URL(fileURLWithPath: "/two/ride.gpx")
        let button = try XCTUnwrap(descendants(view).compactMap { $0 as? RouteOpenButton }.first)
        let frame = try XCTUnwrap(descendants(view).compactMap { $0 as? NSButton }.first { $0.title == "Frame & Save" })
        let map = try XCTUnwrap(descendants(view).compactMap { $0 as? RouteMapContainer }.first)
        func box(_ item: NSView) -> CGRect { item.convert(item.bounds, to: view) }
        XCTAssertFalse(button.isEnabled)
        for width: CGFloat in [900, 600, 420, 360, 900] {
            panel.setContentSize(CGSize(width: width, height: 680))
            view.display(route, url: first)
            view.layoutSubtreeIfNeeded()
            let initial = box(button), actions = box(frame)
            let links = try XCTUnwrap(button.superview as? NSStackView)
            let tip = try XCTUnwrap(links.arrangedSubviews.last)
            XCTAssertFalse(button.isHiddenOrHasHiddenAncestor)
            XCTAssertEqual(box(links).maxX, width - 20, accuracy: 1)
            XCTAssertEqual(initial.midY, box(tip).midY, accuracy: 1)
            XCTAssertGreaterThanOrEqual(initial.minX, 12)
            XCTAssertLessThan(initial.maxX, box(tip).minX)
            XCTAssertEqual(box(map.controls).minX, 20, accuracy: 1)
            XCTAssertLessThanOrEqual(box(map.controls).maxX, width - 19)
            XCTAssertFalse(initial.intersects(actions))
            panel.makeFirstResponder(button)
            button.performClick(nil)
            XCTAssertEqual(files.last, first)
            XCTAssertFalse(button.isEnabled)
            view.loading(filename: route.filename)
            XCTAssertFalse(button.isEnabled)
            view.display(route, url: second)
            complete?(false)
            XCTAssertTrue(button.failure.isHidden)
            button.performClick(nil)
            XCTAssertEqual(files.last, second)
            complete?(false)
            XCTAssertFalse(button.failure.isHidden)
            for _ in 0..<2 {
                view.toggleFrame()
                view.layoutSubtreeIfNeeded()
                XCTAssertEqual(box(button).minX, initial.minX, accuracy: 1)
                XCTAssertEqual(box(button).maxY, initial.maxY, accuracy: 1)
                XCTAssertEqual(box(frame).minX, actions.minX, accuracy: 1)
                XCTAssertFalse(box(button).intersects(box(button.failure)))
            }
            view.showError(CocoaError(.fileReadCorruptFile))
            XCTAssertFalse(button.isEnabled)
        }
    }
}
