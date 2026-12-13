import AppKit
import MapKit

/// The map helper loads imagery outside Quick Look's tile-resource sandbox.
final class RouteMapView: NSView, RouteMapRenderer {
    var trace = RouteTrace() {
        didSet { if trace != oldValue { needsDisplay = true } }
    }
    private var summary: RouteSummary?
    private(set) var snapshot: AppleMapImage?
    private var snapshotViewport: MKMapRect?
    private var cursor: RouteCoordinate?
    private let client = AppleMapSnapshotClient()
    private(set) var viewport: MKMapRect?
    private var isOverview = true
    var exportSize: CGSize? {
        didSet { if oldValue != exportSize { scheduleRender() } }
    }
    private var snapshotReady = false
    private var pendingRender: DispatchWorkItem?
    private var loadTimeout: DispatchWorkItem?
    private var lastSize = NSSize.zero
    private var dragPoint: NSPoint?
    private let unavailableMessage = "Apple Maps is unavailable. Try Fit Route to reload the map."
    var onStatus: ((String) -> Void)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        clipsToBounds = true
        setAccessibilityLabel("Apple Maps recorded route map. Drag to pan, scroll to zoom.")
        let zoomIn = NSButton(title: "+", target: self, action: #selector(increaseZoom))
        let zoomOut = NSButton(title: "−", target: self, action: #selector(decreaseZoom))
        zoomIn.setAccessibilityLabel("Zoom in")
        zoomOut.setAccessibilityLabel("Zoom out")
        let controls = NSStackView(views: [zoomIn, zoomOut])
        controls.orientation = .vertical
        controls.spacing = 2
        controls.translatesAutoresizingMaskIntoConstraints = false
        addSubview(controls)
        NSLayoutConstraint.activate([
            controls.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            controls.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -32),
            zoomIn.widthAnchor.constraint(equalToConstant: 32),
            zoomOut.widthAnchor.constraint(equalTo: zoomIn.widthAnchor)
        ])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
    override var acceptsFirstResponder: Bool { true }

    func display(_ summary: RouteSummary) {
        reset()
        self.summary = summary
        fitRoute()
    }
    func reset() {
        pendingRender?.cancel()
        pendingRender = nil
        loadTimeout?.cancel()
        loadTimeout = nil
        client.cancel()
        snapshot = nil
        snapshotViewport = nil
        cursor = nil
        summary = nil
        viewport = nil
        isOverview = true
        dragPoint = nil
        needsDisplay = true
    }
    func fitRoute() {
        guard let routeBounds = summary?.mapBounds else { return }
        isOverview = true
        viewport = RouteSnapshotViewport.fit(routeBounds, size: bounds.size)
        scheduleRender()
    }

    func setCursor(_ coordinate: RouteCoordinate?) {
        guard coordinate != cursor else { return }
        cursor = coordinate
        needsDisplay = true
    }
    override func layout() {
        super.layout()
        guard bounds.size != lastSize, bounds.width > 1, bounds.height > 1 else { return }
        let previousSize = lastSize
        lastSize = bounds.size
        if let viewport, !isOverview, previousSize.width > 1, previousSize.height > 1 {
            self.viewport = RouteSnapshotViewport.resize(viewport, to: bounds.size)
            scheduleRender()
        } else { fitRoute() }
    }
    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSBezierPath(rect: bounds).addClip()
        NSColor.textBackgroundColor.setFill()
        bounds.fill()
        guard let summary, let viewport = snapshotViewport ?? viewport else { return }
        snapshot?.image.draw(in: bounds)
        let projection = snapshot?.projection ?? .fitted(to: viewport)
        RouteSnapshotDrawing.draw(summary, projection: projection, viewport: viewport, in: bounds,
                                  trace: trace.stroke(for: .apple), cursor: cursor)
    }
    func capture(size: CGSize) throws -> NSImage {
        guard snapshotReady, let summary, let snapshot, let snapshotViewport,
              bounds.width > 1, bounds.height > 1 else { throw FrameError.loading }
        let rect = NSRect(origin: .zero, size: bounds.size)
        let stroke = trace.stroke(for: .apple)
        return NSImage(size: size, flipped: false) { output in
            let transform = NSAffineTransform()
            transform.scaleX(by: output.width / rect.width, yBy: output.height / rect.height)
            transform.concat()
            snapshot.image.draw(in: rect)
            RouteSnapshotDrawing.draw(summary, projection: snapshot.projection, viewport: snapshotViewport, in: rect, trace: stroke)
            return true
        }
    }
    private func scheduleRender() {
        snapshotReady = false
        pendingRender?.cancel()
        loadTimeout?.cancel()
        client.cancel()
        guard summary != nil, viewport != nil, bounds.width > 1, bounds.height > 1 else { return }
        if snapshot == nil { needsDisplay = true }
        let work = DispatchWorkItem { [weak self] in self?.render() }
        pendingRender = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }
    private func render() {
        guard let viewport, summary != nil else { return }
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let size = exportSize.map { CGSize(width: $0.width / 2, height: $0.height / 2) } ?? bounds.size
        let request = AppleMapSnapshotRequest(viewport: viewport, size: size, dark: dark)
        if snapshot == nil { onStatus?("Loading Apple Maps…") }
        let timeout = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.client.cancel()
            self.onStatus?(self.unavailableMessage)
        }
        loadTimeout = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: timeout)
        client.load(request) { [weak self] result in
            guard let self else { return }
            self.loadTimeout?.cancel()
            if let result {
                self.snapshotReady = true
                self.snapshot = result
                self.snapshotViewport = viewport
                self.needsDisplay = true
            }
            self.onStatus?(result == nil ? self.unavailableMessage : "")
        }
    }
    private func zoom(_ factor: Double) {
        guard let viewport else { return }
        isOverview = false
        self.viewport = RouteSnapshotViewport.zoom(viewport, factor: factor)
        scheduleRender()
    }
    @objc private func increaseZoom() { zoom(0.5) }
    @objc private func decreaseZoom() { zoom(2) }
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        dragPoint = convert(event.locationInWindow, from: nil)
    }
    override func mouseDragged(with event: NSEvent) {
        guard let previous = dragPoint, let viewport else { return }
        isOverview = false
        let point = convert(event.locationInWindow, from: nil)
        self.viewport = RouteSnapshotViewport.pan(viewport, delta: NSPoint(x: point.x - previous.x, y: point.y - previous.y), size: bounds.size)
        dragPoint = point
        scheduleRender()
    }
    override func mouseUp(with event: NSEvent) { dragPoint = nil }
    override func scrollWheel(with event: NSEvent) { zoom(pow(2, -max(-1, min(1, event.scrollingDeltaY * 0.02)))) }
    override func magnify(with event: NSEvent) { zoom(pow(2, -event.magnification)) }
    override func keyDown(with event: NSEvent) {
        switch event.charactersIgnoringModifiers {
        case "+", "=": increaseZoom()
        case "-", "−": decreaseZoom()
        default: super.keyDown(with: event)
        }
    }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    deinit { pendingRender?.cancel(); loadTimeout?.cancel() }
}
