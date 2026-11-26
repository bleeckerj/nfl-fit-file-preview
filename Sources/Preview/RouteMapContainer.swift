import AppKit

final class RouteMapContainer: NSView, RouteMapRenderer {
    let controls = NSStackView()
    private let picker = NSPopUpButton(frame: .zero, pullsDown: false)
    private let tilt = NSSlider(value: 0, minValue: 0, maxValue: 60, target: nil, action: nil)
    private let tiltReadout = NSTextField(labelWithString: "Tilt 0°")
    private let placeNames = NSButton(checkboxWithTitle: "Place Names", target: nil, action: nil)
    private let orbit = NSButton(checkboxWithTitle: "Orbit Point", target: nil, action: nil)
    private let rotation = NSSegmentedControl(labels: ["↶", "↷"], trackingMode: .momentary, target: nil, action: nil)
    private lazy var cameraControls = NSStackView(views: [tiltReadout, tilt, rotation, placeNames, orbit])
    private let status = NSTextField(wrappingLabelWithString: "")
    private let apple = RouteMapView()
    private var libre: MapLibreRouteMapView?
    private let resources: MapLibreResources
    private var summary: RouteSummary?
    private var cursor: RouteCoordinate?
    private var pinned: RouteCoordinate?
    private(set) var selectedStyle: RouteMapStyle = .apple
    private(set) var selectedPitch = 0

    init(resources: MapLibreResources = MapLibreResources()) {
        self.resources = resources
        super.init(frame: .zero)
        for style in RouteMapStyle.allCases {
            picker.addItem(withTitle: style.title)
            picker.lastItem?.tag = style.rawValue
        }
        picker.autoenablesItems = false
        for item in picker.itemArray {
            guard let style = RouteMapStyle(rawValue: item.tag) else { continue }
            item.isEnabled = resources.supports(style)
            if style.requiresToken { item.toolTip = "Requires a configured public Mapbox token." }
        }
        picker.target = self; picker.action = #selector(changeStyle)
        picker.setAccessibilityLabel("Map style")
        tilt.target = self; tilt.action = #selector(changeTilt)
        tilt.isContinuous = true
        tilt.setAccessibilityLabel("Map tilt")
        tilt.toolTip = "Adjust tilt from 0° to 60°."
        tiltReadout.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        tilt.widthAnchor.constraint(equalToConstant: 74).isActive = true
        placeNames.target = self; placeNames.action = #selector(changePlaceNames); placeNames.state = .on
        orbit.target = self; orbit.action = #selector(changeOrbit)
        orbit.toolTip = "Select a point on the chart, then turn around that point."
        rotation.target = self; rotation.action = #selector(rotateMap)
        rotation.setToolTip("Rotate left 15°", forSegment: 0)
        rotation.setToolTip("Rotate right 15°", forSegment: 1)
        rotation.setAccessibilityLabel("Map rotation")
        cameraControls.spacing = 6
        cameraControls.isHidden = true
        controls.orientation = .horizontal; controls.spacing = 10
        for view in [picker, cameraControls] { controls.addArrangedSubview(view) }
        status.font = .systemFont(ofSize: 12)
        status.drawsBackground = true; status.backgroundColor = .textBackgroundColor
        status.isHidden = true
        addRenderer(apple)
        status.translatesAutoresizingMaskIntoConstraints = false
        addSubview(status)
        NSLayoutConstraint.activate([
            status.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            status.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            status.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -64)
        ])
        picker.isEnabled = false
        apple.onStatus = { [weak self] message in
            guard let self, self.selectedStyle == .apple else { return }
            self.status.stringValue = message
            self.status.isHidden = message.isEmpty
        }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func display(_ summary: RouteSummary) {
        self.summary = summary
        picker.isEnabled = summary.hasMapContent
        updateControls()
        if selectedStyle == .apple { apple.display(summary) }
        else { mapLibre().display(summary) }
    }
    func reset() {
        cursor = nil
        pinned = nil
        orbit.state = .off
        updatePitch(0)
        summary = nil
        apple.reset(); libre?.reset()
        picker.isEnabled = false
        updateControls()
        status.isHidden = true
    }
    func fitRoute() {
        orbit.state = .off
        updatePitch(0)
        if selectedStyle == .apple { apple.fitRoute() } else { libre?.fitRoute() }
    }
    func setCursor(_ coordinate: RouteCoordinate?) {
        cursor = coordinate
        if selectedStyle == .apple { apple.setCursor(coordinate) } else { libre?.setCursor(coordinate) }
    }
    func setPinned(_ coordinate: RouteCoordinate?) {
        pinned = coordinate
        if coordinate == nil { orbit.state = .off; libre?.setOrbit(nil) }
        else if orbit.state == .on { libre?.setOrbit(coordinate) }
        updateControls()
    }
    func select(_ style: RouteMapStyle) {
        guard resources.supports(style) else { return }
        let old = selectedStyle
        selectedStyle = style
        picker.selectItem(withTag: style.rawValue)
        apple.isHidden = style != .apple
        libre?.isHidden = style == .apple
        status.isHidden = true
        if style == .apple { libre?.reset() }
        if old == .apple && style != .apple { apple.reset() }
        if style == .apple { orbit.state = .off }
        updateControls()
        if let summary {
            display(summary)
            setCursor(cursor)
        }
    }
    private func mapLibre() -> MapLibreRouteMapView {
        if libre == nil {
            let view = MapLibreRouteMapView(resources: resources)
            view.onStatus = { [weak self] message in
                guard let self, self.selectedStyle != .apple else { return }
                self.status.stringValue = message
                self.status.isHidden = message.isEmpty
            }
            view.onPitchChange = { [weak self] pitch in
                self?.updatePitch(pitch)
            }
            libre = view; addRenderer(view)
        }
        libre!.style = selectedStyle; libre!.pitch = selectedPitch
        libre!.showsPlaceNames = placeNames.state == .on
        libre!.orbitPoint = orbit.state == .on ? pinned : nil
        libre!.isHidden = false
        return libre!
    }
    private func addRenderer(_ view: NSView) {
        view.translatesAutoresizingMaskIntoConstraints = false
        addSubview(view, positioned: .below, relativeTo: subviews.last)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: leadingAnchor), view.trailingAnchor.constraint(equalTo: trailingAnchor),
            view.topAnchor.constraint(equalTo: topAnchor), view.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }
    @objc private func changeStyle() { select(RouteMapStyle(rawValue: picker.selectedTag()) ?? .apple) }
    @objc private func changeTilt() {
        updatePitch(tilt.integerValue)
        libre?.setPitch(selectedPitch)
    }

    @objc private func changePlaceNames() { libre?.setPlaceNames(placeNames.state == .on) }
    @objc private func changeOrbit() { libre?.setOrbit(orbit.state == .on ? pinned : nil) }
    @objc private func rotateMap() { libre?.rotate(rotation.selectedSegment == 0 ? -15 : 15) }

    private func updatePitch(_ pitch: Int) {
        selectedPitch = pitch
        tilt.integerValue = pitch
        tiltReadout.stringValue = "Tilt \(pitch)°"
    }

    private func updateControls() {
        cameraControls.isHidden = summary == nil || selectedStyle == .apple
        orbit.isEnabled = pinned != nil
    }
}
