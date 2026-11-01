import AppKit
import MapKit

/// Map snapshots avoid the tile-resource sandbox failure of MKMapView in Quick Look.
final class RouteMapView: NSView, RouteMapRenderer {
    private var summary: RouteSummary?
    private var snapshot: MKMapSnapshotter.Snapshot?
    private var snapshotter: MKMapSnapshotter?
    private(set) var viewport: MKMapRect?
    private var isOverview = true
    private var pendingRender: DispatchWorkItem?
    private var loadTimeout: DispatchWorkItem?
    private var lastSize = NSSize.zero
    private var dragPoint: NSPoint?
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
        snapshotter?.cancel()
        snapshotter = nil
        snapshot = nil
        summary = nil
        viewport = nil
        isOverview = true
        dragPoint = nil
        needsDisplay = true
    }
    func fitRoute() {
        guard let summary, let routeBounds = RouteBounds(segments: summary.segments) else { return }
        isOverview = true
        viewport = RouteSnapshotViewport.fit(routeBounds, size: bounds.size)
        scheduleRender()
    }
    override func layout() {
        super.layout()
        guard bounds.size != lastSize, bounds.width > 1, bounds.height > 1 else { return }
        let previousSize = lastSize
        lastSize = bounds.size
        if var viewport, !isOverview, previousSize.width > 1, previousSize.height > 1 {
            let height = viewport.width * bounds.height / bounds.width
            viewport = MKMapRect(x: viewport.minX, y: viewport.midY - height / 2, width: viewport.width, height: height)
            self.viewport = viewport
            scheduleRender()
        } else { fitRoute() }
    }
    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSBezierPath(rect: bounds).addClip()
        NSColor.textBackgroundColor.setFill()
        bounds.fill()
        if let snapshot, let summary { RouteSnapshotDrawing.draw(snapshot, summary: summary, in: bounds) }
    }
    private func scheduleRender() {
        pendingRender?.cancel()
        loadTimeout?.cancel()
        snapshotter?.cancel()
        snapshotter = nil
        guard summary != nil, viewport != nil, bounds.width > 1, bounds.height > 1 else { return }
        let work = DispatchWorkItem { [weak self] in self?.render() }
        pendingRender = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }
    private func render() {
        guard let viewport, summary != nil else { return }
        let options = MKMapSnapshotter.Options()
        options.mapRect = viewport
        options.size = bounds.size
        options.mapType = .standard
        options.appearance = effectiveAppearance
        let loader = MKMapSnapshotter(options: options)
        snapshotter = loader
        if snapshot == nil { onStatus?("Loading Apple Maps…") }
        let timeout = DispatchWorkItem { [weak self, weak loader] in
            guard let self, let loader, self.snapshotter === loader else { return }
            loader.cancel()
            self.snapshotter = nil
            self.onStatus?("Apple Maps is unavailable. Route statistics remain available. Try Fit Route to retry.")
        }
        loadTimeout = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: timeout)
        loader.start(with: .main) { [weak self, weak loader] result, _ in
            guard let self, let loader, self.snapshotter === loader else { return }
            self.loadTimeout?.cancel()
            self.snapshotter = nil
            if let result {
                self.snapshot = result
                self.onStatus?("")
                self.needsDisplay = true
            } else { self.onStatus?("Apple Maps is unavailable. Route statistics remain available. Try Fit Route to retry.") }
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
    deinit { pendingRender?.cancel(); loadTimeout?.cancel(); snapshotter?.cancel() }
}
