import AppKit
import Combine

final class RouteMapContainer: NSView, RouteMapRenderer {
    let controls = NSStackView()
    let mode = NSSegmentedControl(labels: ["Map", "Terrain"], trackingMode: .selectOne, target: nil, action: nil)
    var onModeChange: ((Bool) -> Void)?
    var onTraceChange: ((TraceStroke) -> Void)?
    var trace = RouteTrace() {
        didSet {
            guard trace != oldValue else { return }
            apple.trace = trace
            libre?.trace = trace
            terrain?.trace = trace
            updateTraceControls()
        }
    }
    private let picker = MapStylePicker(styles: RouteMapStyle.allCases)
    private let surfacePicker = MapStylePicker(styles: [.relief, .blackbird, .satellite])
    private var tokenObservation: AnyCancellable?
    private let backgroundPicker = TerrainBackgroundPicker()
    private let tilt = NSSlider(value: 0, minValue: 0, maxValue: 60, target: nil, action: nil)
    private let tiltReadout = NSTextField(labelWithString: "Tilt 0°")
    private let placeNames = NSButton(checkboxWithTitle: "Place Names", target: nil, action: nil)
    private let terrainNames = NSButton(checkboxWithTitle: "Place Names", target: nil, action: nil)
    private let orbit = NSButton(checkboxWithTitle: "Orbit Point", target: nil, action: nil)
    private let rotation = NSSegmentedControl(labels: ["↶", "↷"], trackingMode: .momentary, target: nil, action: nil)
    private let mapHeight = HeightControl(name: "Map height exaggeration", initial: 1, width: 74, fontSize: 11)
    private let terrainHeight = HeightControl(name: "Terrain height exaggeration", initial: 1.5, width: 100)
    private var chosenMapHeight: Double?
    private lazy var cameraActions = NSStackView(views: [rotation, placeNames, orbit])
    private lazy var cameraControls = NSStackView(views: [
        NSStackView(views: [tiltReadout, tilt, mapHeight]), cameraActions
    ])
    private lazy var terrainControls = NSStackView(views: [
        NSStackView(views: [surfacePicker, NSTextField(labelWithString: "Background"), backgroundPicker]),
        NSStackView(views: [terrainHeight, terrainNames])
    ])
    var terrainActive = true {
        didSet { terrain?.terrainActive = terrainActive }
    }
    private let status = NSTextField(wrappingLabelWithString: "")
    private let apple = RouteMapView()
    private var libre: MapLibreRouteMapView?
    private var terrain: MapLibreRouteMapView?
    private(set) var showsTerrain = false
    private let resources: MapLibreResources
    private var summary: RouteSummary?
    private var cursor: RouteCoordinate?
    private var pinned: RouteCoordinate?
    private var preferredTerrainSurface: RouteMapStyle?
    private(set) var selectedStyle: RouteMapStyle = .apple
    private(set) var selectedPitch = 0

    private var terrainStyle: RouteMapStyle {
        preferredTerrainSurface ?? (selectedStyle.requiresToken ? selectedStyle : .relief)
    }

    private func updateTraceControls() {
        onTraceChange?(trace.stroke(for: showsTerrain ? terrainStyle : selectedStyle, terrain: showsTerrain))
    }

    init(resources supplied: MapLibreResources? = nil) {
        let resources = supplied ?? MapLibreResources()
        self.resources = resources
        super.init(frame: .zero)
        for control in [picker, surfacePicker] {
            control.onOpen = { [weak self] in self?.refreshMapbox() }
            control.onSettings = { [weak self] in
                MapboxSettingsLink.open { [weak self] in
                    self?.status.stringValue = MapboxSettingsLink.directions
                    self?.status.isHidden = false
                }
            }
            control.refresh(resources)
        }
        picker.onStyle = { [weak self] in self?.select($0) }
        picker.setAccessibilityLabel("Map style")
        surfacePicker.onStyle = { [weak self] in self?.changeSurface($0) }
        surfacePicker.setAccessibilityLabel("Terrain surface")
        surfacePicker.toolTip = "Terrain surface"
        backgroundPicker.onChange = { [weak self] choice in self?.terrain?.terrainBackground = choice }
        tilt.target = self; tilt.action = #selector(changeTilt)
        tilt.isContinuous = true
        tilt.setAccessibilityLabel("Map tilt")
        tilt.toolTip = "Adjust tilt from 0° to 60°, or hold ⌘ and drag up or down on the map."
        tiltReadout.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        tilt.widthAnchor.constraint(equalToConstant: 74).isActive = true
        tiltReadout.widthAnchor.constraint(equalToConstant: 42).isActive = true
        for button in [placeNames, terrainNames] {
            button.target = self
            button.action = #selector(changePlaceNames(_:))
            button.state = .on
        }
        orbit.target = self; orbit.action = #selector(changeOrbit)
        orbit.toolTip = "Keep the selected chart point centered while you rotate. Turn off to pan."
        rotation.target = self; rotation.action = #selector(rotateMap)
        let rotationHelp = "Control-scroll or Option-scroll to rotate around the center of the view."
        rotation.setToolTip("Rotate left 15°. " + rotationHelp, forSegment: 0)
        rotation.setToolTip("Rotate right 15°. " + rotationHelp, forSegment: 1)
        rotation.setAccessibilityLabel("Map rotation")
        rotation.setAccessibilityHelp(rotationHelp)
        cameraControls.spacing = 6
        for case let row as NSStackView in cameraControls.arrangedSubviews { row.spacing = 6 }
        cameraControls.isHidden = true
        mode.selectedSegment = 0
        mode.isHidden = true
        mode.target = self; mode.action = #selector(selectViewMode)
        mode.setAccessibilityLabel("Map or terrain view")
        mode.setToolTip("Drag to rotate, Shift-drag or right-drag to pan, and scroll or pinch to zoom. " + rotationHelp, forSegment: 1)
        terrainHeight.onChange = { [weak self] in self?.terrain?.setTerrainHeight($0) }
        mapHeight.onChange = { [weak self] height in
            self?.chosenMapHeight = height
            self?.libre?.mapHeight = height
        }
        terrainControls.isHidden = true
        controls.orientation = .horizontal; controls.spacing = 10
        for view in [picker, cameraControls, terrainControls] { controls.addArrangedSubview(view) }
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
        tokenObservation = resources.credentials.$status.dropFirst().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.applyMapboxStatus() }
        apple.onStatus = { [weak self] message in
            guard let self, !self.showsTerrain, self.selectedStyle == .apple else { return }
            self.status.stringValue = message
            self.status.isHidden = message.isEmpty
        }
        apple.onPitchChange = { [weak self] pitch in self?.updatePitch(pitch) }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        layoutControls(width: superview?.bounds.width ?? newSize.width)
    }

    private func layoutControls(width: CGFloat) {
        let compact = width < 676
        terrainControls.orientation = compact ? .vertical : .horizontal
        terrainControls.alignment = compact ? .leading : .centerY
        let wrap = width < 716
        cameraControls.orientation = wrap ? .vertical : .horizontal
        cameraControls.alignment = wrap ? .leading : .centerY
        let stack = width < 480 && !cameraControls.isHidden
        controls.spacing = cameraControls.isHidden ? 10 : 6
        controls.orientation = stack ? .vertical : .horizontal
        controls.alignment = stack ? .leading : .centerY
    }

    func display(_ summary: RouteSummary) {
        refreshMapbox()
        self.summary = summary
        picker.isEnabled = summary.hasMapContent
        updateControls()
        if showsTerrain { displayTerrain(summary) }
        else if selectedStyle == .apple {
            apple.display(summary)
            apple.setPitch(selectedPitch)
        }
        else { mapLibre().display(summary) }
    }
    func reset() {
        cursor = nil
        pinned = nil
        orbit.state = .off
        updatePitch(0)
        summary = nil
        showsTerrain = false
        preferredTerrainSurface = nil
        mode.selectedSegment = 0
        terrainHeight.reset()
        chosenMapHeight = nil
        apple.reset(); libre?.reset(); terrain?.reset(); terrain?.isHidden = true
        apple.isHidden = selectedStyle != .apple
        libre?.isHidden = selectedStyle == .apple
        onModeChange?(false)
        picker.isEnabled = false
        updateControls()
        status.isHidden = true
    }
    func fitRoute() {
        if showsTerrain { terrain?.fitRoute(); return }
        orbit.state = .off
        updatePitch(0)
        if selectedStyle == .apple { apple.fitRoute() } else { libre?.fitRoute() }
    }
    func capture(size: CGSize) async throws -> NSImage {
        if !showsTerrain && selectedStyle == .apple { return try apple.capture(size: size) }
        guard let view = showsTerrain ? terrain : libre else { throw FrameError.loading }
        let image = try await view.capture(size: size)
        guard !view.isHidden else { throw FrameError.changed }
        return image
    }

    func rotateTerrain(_ degrees: Int) { terrain?.rotate(Double(degrees)) }
    func setExportSize(_ size: CGSize?) { apple.exportSize = size }
    func setCursor(_ coordinate: RouteCoordinate?) {
        cursor = coordinate
        if showsTerrain { terrain?.setCursor(coordinate) }
        else if selectedStyle == .apple { apple.setCursor(coordinate) }
        else { libre?.setCursor(coordinate) }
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
        picker.display(style)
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
                guard let self, !self.showsTerrain, self.selectedStyle != .apple else { return }
                self.status.stringValue = message
                self.status.isHidden = message.isEmpty
            }
            view.onPitchChange = { [weak self] pitch in
                self?.updatePitch(pitch)
            }
            libre = view; addRenderer(view)
        }
        libre!.style = selectedStyle; libre!.pitch = selectedPitch
        libre!.mapHeight = mapHeight.value
        libre!.trace = trace
        libre!.showsPlaceNames = placeNames.state == .on
        libre!.orbitPoint = orbit.state == .on ? pinned : nil
        libre!.isHidden = false
        return libre!
    }

    private func terrainView() -> MapLibreRouteMapView {
        if let terrain { terrain.isHidden = false; return terrain }
        let view = MapLibreRouteMapView(resources: resources, rendersTerrain: true)
        view.terrainHeight = terrainHeight.value
        view.onStatus = { [weak self] message in
            guard let self, self.showsTerrain else { return }
            self.status.stringValue = message
            self.status.isHidden = message.isEmpty
        }
        terrain = view
        addRenderer(view)
        return view
    }

    private func displayTerrain(_ summary: RouteSummary) {
        let style = terrainStyle
        surfacePicker.display(style)
        let view = terrainView()
        view.style = style
        view.trace = trace
        view.terrainBackground = backgroundPicker.background
        view.showsPlaceNames = terrainNames.state == .on
        view.terrainActive = terrainActive
        view.display(summary)
    }
    private func addRenderer(_ view: NSView) {
        view.translatesAutoresizingMaskIntoConstraints = false
        addSubview(view, positioned: .below, relativeTo: subviews.last)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: leadingAnchor), view.trailingAnchor.constraint(equalTo: trailingAnchor),
            view.topAnchor.constraint(equalTo: topAnchor), view.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }
    private func refreshMapbox() {
        resources.credentials.refresh()
        applyMapboxStatus()
    }

    private func applyMapboxStatus() {
        picker.refresh(resources)
        surfacePicker.refresh(resources)
        guard !resources.credentials.status.enabled else { return }
        if terrainStyle.requiresToken {
            surfacePicker.display(.relief)
            changeSurface(.relief)
        }
        if selectedStyle.requiresToken {
            if showsTerrain {
                selectedStyle = .apple
                picker.display(.apple)
                libre?.reset()
                if let summary { apple.display(summary); apple.setPitch(selectedPitch) }
                updateControls()
            } else { select(.apple) }
        }
    }

    private func changeSurface(_ style: RouteMapStyle) {
        guard resources.supports(style) else { return }
        preferredTerrainSurface = style
        terrain?.setTerrainSurface(style)
        updateTraceControls()
    }
    @objc private func changeTilt() {
        updatePitch(tilt.integerValue)
        if selectedStyle == .apple { apple.setPitch(selectedPitch) }
        else { libre?.setPitch(selectedPitch) }
    }

    @objc private func changePlaceNames(_ sender: NSButton) {
        placeNames.state = sender.state
        terrainNames.state = sender.state
        libre?.setPlaceNames(sender.state == .on)
        terrain?.setPlaceNames(sender.state == .on)
    }
    @objc private func changeOrbit() { libre?.setOrbit(orbit.state == .on ? pinned : nil) }
    @objc private func rotateMap() {
        guard rotation.selectedSegment >= 0 else { return }
        let degrees = rotation.selectedSegment == 0 ? -15.0 : 15.0
        if selectedStyle == .apple { apple.rotate(degrees) }
        else { libre?.rotate(degrees) }
    }

    @objc private func selectViewMode() {
        guard let summary, summary.hasRouteLine else { return }
        showsTerrain = mode.selectedSegment == 1
        status.isHidden = true
        apple.isHidden = showsTerrain || selectedStyle != .apple
        libre?.isHidden = showsTerrain || selectedStyle == .apple
        if showsTerrain {
            displayTerrain(summary)
        } else {
            terrain?.reset()
            terrain?.isHidden = true
        }
        setCursor(cursor)
        updateControls()
        onModeChange?(showsTerrain)
    }

    private func updatePitch(_ pitch: Int) {
        selectedPitch = pitch
        tilt.integerValue = pitch
        tiltReadout.stringValue = "Tilt \(pitch)°"
    }

    private func updateControls() {
        updateTraceControls()
        mode.isHidden = summary?.hasRouteLine != true || !resources.supports(.relief)
        cameraControls.isHidden = showsTerrain || summary == nil
        let usesApple = selectedStyle == .apple
        placeNames.isHidden = usesApple
        let height = chosenMapHeight ?? (selectedStyle == .satellite ? 1.15 : 1)
        mapHeight.display(usesApple ? 1 : height, unavailableReason: usesApple
            ? "Choose Relief, Blackbird, or Satellite to adjust terrain height." : nil)
        picker.isHidden = showsTerrain
        terrainControls.isHidden = !showsTerrain
        orbit.isHidden = usesApple || pinned == nil
        layoutControls(width: superview?.bounds.width ?? bounds.width)
    }
}
