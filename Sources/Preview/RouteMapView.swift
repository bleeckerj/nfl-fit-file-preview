import AppKit
import MapKit

/// The app loads MapKit images locally. Quick Look delegates them to the map helper.
final class RouteMapView: NSView, RouteMapRenderer {
    var trace = RouteTrace() {
        didSet { if trace != oldValue { canvas.setNeedsDisplay() } }
    }
    private var summary: RouteSummary?
    private(set) var snapshot: AppleMapImage?
    private var canvasViewport: MKMapRect?
    private var canvasProjection: AppleMapProjection? {
        snapshot?.projection ?? canvasViewport.map { .fitted(to: $0) }
    }
    private var cursor: RouteCoordinate?
    private let client: AppleMapSnapshotLoading
    private let canvas = RouteSnapshotCanvas()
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
    private var tiltStart: (y: CGFloat, pitch: Int)?
    private var rotation = RouteScrollRotation()
    private(set) var pitch = 0
    private(set) var heading = 0.0
    var onPitchChange: ((Int) -> Void)?
    private var didPan = false
    private let unavailableMessage = "Apple Maps is unavailable. Try Fit Route to reload the map."
    var onStatus: ((String) -> Void)?

    override convenience init(frame: NSRect) {
        self.init(frame: frame, client: AppleMapSnapshotClient())
    }

    init(frame: NSRect, client: AppleMapSnapshotLoading) {
        self.client = client
        super.init(frame: frame)
        wantsLayer = true
        clipsToBounds = true
        canvas.needsDisplayOnBoundsChange = true
        canvas.drawMap = { [weak self] rect in
            self?.effectiveAppearance.performAsCurrentDrawingAppearance { self?.drawMap(in: rect) }
        }
        layer?.addSublayer(canvas)
        setAccessibilityLabel("Apple Maps route. Drag to pan, scroll to zoom, Command-drag to tilt, Option-scroll to rotate.")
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

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        canvas.contentsScale = window?.backingScaleFactor ?? 1
        canvas.setNeedsDisplay()
    }

    func display(_ summary: RouteSummary) {
        reset()
        self.summary = summary
        fitRoute()
    }
    func reset() {
        cancelRender()
        snapshot = nil
        canvasViewport = nil
        cursor = nil
        summary = nil
        viewport = nil
        isOverview = true
        dragPoint = nil
        tiltStart = nil
        pitch = 0
        heading = 0
        rotation = RouteScrollRotation()
        didPan = false
        canvas.frame = .zero
        canvas.contents = nil
    }
    func fitRoute() {
        guard let routeBounds = summary?.mapBounds else { return }
        pitch = 0
        heading = 0
        isOverview = true
        viewport = RouteSnapshotViewport.fit(routeBounds, size: bounds.size)
        scheduleRender()
    }

    func setPitch(_ degrees: Int) {
        let value = max(0, min(60, degrees))
        guard pitch != value else { return }
        pitch = value
        onPitchChange?(value)
        cameraChanged()
    }

    func rotate(_ degrees: Double) {
        guard degrees.isFinite, degrees != 0 else { return }
        heading = (heading + degrees).truncatingRemainder(dividingBy: 360)
        if heading < 0 { heading += 360 }
        cameraChanged()
    }

    private func cameraChanged() {
        isOverview = false
        snapshotReady = false
        if pendingRender == nil, loadTimeout == nil { scheduleRender() }
    }

    func setCursor(_ coordinate: RouteCoordinate?) {
        guard coordinate != cursor else { return }
        cursor = coordinate
        canvas.setNeedsDisplay()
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
        NSColor.textBackgroundColor.setFill()
        bounds.fill()
    }
    private func positionCanvas() {
        guard let viewport, viewport.width > 0, viewport.height > 0 else { return }
        if snapshot == nil, !didPan || canvasViewport == nil {
            canvasViewport = RouteSnapshotViewport.padded(viewport, size: bounds.size).viewport
            canvas.setNeedsDisplay()
        }
        guard let canvasViewport, let canvasProjection else { return }
        canvas.frame = RouteSnapshotViewport.imageFrame(canvasViewport, projection: canvasProjection,
                                                       showing: viewport, in: bounds)
    }
    private func drawMap(in bounds: NSRect) {
        guard let summary, let canvasViewport, let canvasProjection else { return }
        snapshot?.image.draw(in: bounds)
        RouteSnapshotDrawing.draw(summary, projection: canvasProjection, viewport: canvasViewport, in: bounds,
                                  trace: trace.stroke(for: .apple), cursor: cursor)
    }
    func capture(size: CGSize) throws -> NSImage {
        guard snapshotReady, let summary, let snapshot, let canvasViewport,
              bounds.width > 1, bounds.height > 1 else { throw FrameError.loading }
        let rect = canvas.frame
        let viewSize = bounds.size
        let stroke = trace.stroke(for: .apple)
        return NSImage(size: size, flipped: false) { output in
            let transform = NSAffineTransform()
            transform.scaleX(by: output.width / viewSize.width, yBy: output.height / viewSize.height)
            transform.concat()
            snapshot.image.draw(in: rect)
            RouteSnapshotDrawing.draw(summary, projection: snapshot.projection, viewport: canvasViewport, in: rect, trace: stroke)
            return true
        }
    }
    private func cancelRender() {
        snapshotReady = false
        pendingRender?.cancel()
        pendingRender = nil
        loadTimeout?.cancel()
        loadTimeout = nil
        client.cancel()
    }
    private func scheduleRender() {
        cancelRender()
        guard summary != nil, viewport != nil, bounds.width > 1, bounds.height > 1 else { return }
        positionCanvas()
        let work = DispatchWorkItem { [weak self] in self?.render() }
        pendingRender = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }
    private func render() {
        guard let viewport, summary != nil, bounds.width > 1, bounds.height > 1 else { return }
        pendingRender = nil
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let size = exportSize.map { CGSize(width: $0.width / 2, height: $0.height / 2) } ?? bounds.size
        let source = RouteSnapshotViewport.padded(viewport, size: size)
        let request = AppleMapSnapshotRequest(viewport: source.viewport, size: source.size, dark: dark,
                                              pitch: pitch, heading: heading)
        if snapshot == nil { onStatus?("Loading Apple Maps…") }
        let timeout = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.client.cancel()
            self.loadTimeout = nil
            self.onStatus?(self.unavailableMessage)
        }
        loadTimeout = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: timeout)
        client.load(request) { [weak self] result in
            guard let self else { return }
            self.loadTimeout?.cancel()
            self.loadTimeout = nil
            let changed = self.pitch != request.pitch || self.heading != request.heading
            defer { if changed { self.render() } }
            if let result {
                if self.didPan, self.snapshot != nil, let current = self.viewport {
                    let next = RouteSnapshotViewport.imageFrame(source.viewport, projection: result.projection,
                                                                showing: current, in: self.bounds)
                    guard self.canvas.canReplace(with: next, in: self.bounds) else { return }
                }
                self.snapshotReady = !self.didPan && !changed
                self.snapshot = result
                self.canvasViewport = source.viewport
                self.positionCanvas()
                self.canvas.setNeedsDisplay()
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
        didPan = false
        dragPoint = convert(event.locationInWindow, from: nil)
        if !event.modifierFlags.isDisjoint(with: [.command, .shift]), let dragPoint {
            tiltStart = (dragPoint.y, pitch)
        }
    }
    override func mouseDragged(with event: NSEvent) {
        guard let previous = dragPoint, let viewport else { return }
        let point = convert(event.locationInWindow, from: nil)
        if let tiltStart {
            setPitch(tiltStart.pitch + Int(((point.y - tiltStart.y) * 0.25).rounded()))
            return
        }
        guard previous != point else { return }
        if !didPan, snapshot != nil { cancelRender() }
        didPan = true
        isOverview = false
        let delta = NSPoint(x: point.x - previous.x, y: point.y - previous.y)
        self.viewport = RouteSnapshotViewport.pan(viewport, delta: delta, size: canvas.frame.size,
                                                  projection: canvasProjection)
        dragPoint = point
        positionCanvas()
        // Refill near the edge without restarting an in-flight request on every event.
        if loadTimeout == nil, pendingRender == nil,
           !canvas.frame.contains(bounds.insetBy(dx: -bounds.width * 0.05, dy: -bounds.height * 0.05)) {
            render()
        }
    }
    override func mouseUp(with event: NSEvent) {
        dragPoint = nil
        tiltStart = nil
        guard didPan else { return }
        didPan = false
        cancelRender()
        render()
    }
    override func scrollWheel(with event: NSEvent) {
        if let angle = rotation.degrees(for: event) { rotate(angle) }
        else { zoom(pow(2, -max(-1, min(1, event.scrollingDeltaY * 0.02)))) }
    }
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
