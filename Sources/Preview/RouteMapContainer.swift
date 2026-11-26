import AppKit

final class RouteMapContainer: NSView, RouteMapRenderer {
    let controls = NSStackView()
    private let picker = NSPopUpButton(frame: .zero, pullsDown: false)
    private let tilt = NSSegmentedControl(labels: ["Flat", "45°"], trackingMode: .selectOne, target: nil, action: nil)
    private let configurationHint = NSTextField(labelWithString: "Mapbox token not configured")
    private let status = NSTextField(wrappingLabelWithString: "")
    private let apple = RouteMapView()
    private var libre: MapLibreRouteMapView?
    private let resources: MapLibreResources
    private var summary: RouteSummary?
    private var cursor: RouteCoordinate?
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
        for item in picker.itemArray where item.tag != RouteMapStyle.apple.rawValue {
            item.isEnabled = resources.isConfigured
            item.toolTip = "Requires Configuration/MapLibre.local.json with a public Mapbox token, followed by a rebuild."
        }
        picker.target = self; picker.action = #selector(changeStyle)
        picker.setAccessibilityLabel("Map style")
        tilt.target = self; tilt.action = #selector(changeTilt)
        tilt.selectedSegment = 0; tilt.isEnabled = false
        tilt.setAccessibilityLabel("Map tilt")
        configurationHint.font = .systemFont(ofSize: 11)
        configurationHint.textColor = .secondaryLabelColor
        configurationHint.isHidden = resources.isConfigured
        configurationHint.toolTip = "Add a dedicated public token to Configuration/MapLibre.local.json and rebuild. Apple Maps needs no token."
        controls.orientation = .horizontal; controls.spacing = 10
        for view in [picker, tilt, configurationHint] { controls.addArrangedSubview(view) }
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
        picker.isEnabled = summary.start != nil
        tilt.isEnabled = summary.start != nil && selectedStyle != .apple
        if selectedStyle == .apple { apple.display(summary) }
        else { mapLibre().display(summary) }
    }
    func reset() {
        cursor = nil
        summary = nil
        apple.reset(); libre?.reset()
        picker.isEnabled = false; tilt.isEnabled = false
        status.isHidden = true
    }
    func fitRoute() {
        if selectedStyle == .apple { apple.fitRoute() } else { libre?.fitRoute() }
    }
    func setCursor(_ coordinate: RouteCoordinate?) {
        cursor = coordinate
        if selectedStyle == .apple { apple.setCursor(coordinate) } else { libre?.setCursor(coordinate) }
    }
    func select(_ style: RouteMapStyle) {
        guard style == .apple || resources.isConfigured else { return }
        let old = selectedStyle
        selectedStyle = style
        picker.selectItem(withTag: style.rawValue)
        apple.isHidden = style != .apple
        libre?.isHidden = style == .apple
        status.isHidden = true
        if style == .apple { libre?.reset() }
        if old == .apple && style != .apple { apple.reset() }
        tilt.isEnabled = summary != nil && style != .apple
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
                guard let self else { return }
                self.selectedPitch = pitch
                self.tilt.selectedSegment = pitch == 0 ? 0 : (pitch == 45 ? 1 : -1)
                self.tilt.setAccessibilityLabel("Map tilt, \(pitch) degrees")
            }
            libre = view; addRenderer(view)
        }
        libre!.style = selectedStyle; libre!.pitch = selectedPitch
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
        selectedPitch = tilt.selectedSegment == 1 ? 45 : 0
        tilt.setAccessibilityLabel("Map tilt, \(selectedPitch) degrees")
        libre?.setPitch(selectedPitch)
    }
}
