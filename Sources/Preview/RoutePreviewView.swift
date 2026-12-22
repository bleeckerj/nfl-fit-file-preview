import AppKit
import SwiftUI

final class RoutePreviewView: NSView {
    private let titleLabel = NSTextField(labelWithString: "Route")
    private let filenameLabel = NSTextField(labelWithString: "")
    private let detailsLabel = NSTextField(wrappingLabelWithString: "")
    private let messageLabel = NSTextField(wrappingLabelWithString: "")
    private let fitButton = NSButton(title: "Fit Route", target: nil, action: nil)
    private let frameButton = NSButton(title: "Frame & Save", target: nil, action: nil)
    private let openButton: RouteOpenButton?
    private var routeMap: RouteMapContainer { content.map }
    private var inspectionVisibility = [Bool]()
    private let chart = ActivityChartView()
    private let metadataDetails = MetadataDetailsView()
    private let content: RouteFrameStage
    private let layout = NSStackView()
    private var wideHeading: [NSLayoutConstraint] = []
    private var narrowHeading: [NSLayoutConstraint] = []

    init(frame: NSRect, resources: MapLibreResources? = nil, openRoute: RouteOpenButton.Open? = nil) {
        openButton = openRoute.map { RouteOpenButton(open: $0) }
        content = RouteFrameStage(resources: resources ?? MapLibreResources())
        super.init(frame: frame)
        wantsLayer = true
        titleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        titleLabel.lineBreakMode = .byTruncatingMiddle
        content.settings.onNameChange = { [weak self] in self?.setHeading($0) }
        filenameLabel.font = .systemFont(ofSize: 11)
        filenameLabel.textColor = .secondaryLabelColor
        filenameLabel.lineBreakMode = .byTruncatingMiddle
        detailsLabel.font = .systemFont(ofSize: 12)
        detailsLabel.textColor = .secondaryLabelColor
        messageLabel.alignment = .center
        messageLabel.font = .systemFont(ofSize: 15)
        messageLabel.textColor = .secondaryLabelColor
        fitButton.bezelStyle = .rounded
        frameButton.bezelStyle = .rounded
        frameButton.target = self
        frameButton.action = #selector(toggleFrame)
        frameButton.widthAnchor.constraint(equalToConstant: 116).isActive = true
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        filenameLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        fitButton.target = self
        fitButton.action = #selector(fitRoute)
        fitButton.setAccessibilityHelp("Show the entire recorded route")
        chart.onCursorChange = { [weak routeMap] coordinate in routeMap?.setCursor(coordinate) }
        chart.onPin = { [weak routeMap] coordinate in routeMap?.setPinned(coordinate) }
        routeMap.onModeChange = { [weak fitButton, weak content] showsTerrain in
            content?.settings.showTerrain(showsTerrain)
            fitButton?.title = showsTerrain ? "Reset View" : "Fit Route"
            fitButton?.setAccessibilityHelp(showsTerrain ? "Restore the original terrain view" : "Show the entire recorded route")
        }
        let heading = NSStackView(views: [titleLabel, filenameLabel, detailsLabel])
        heading.orientation = .vertical
        heading.alignment = .leading
        heading.spacing = 5
        let header = NSView()
        let actions = NSStackView(views: [routeMap.mode, fitButton, frameButton])
        actions.spacing = 8
        let links = NSStackView()
        links.spacing = 10
        links.alignment = .centerY
        if let openButton { links.addArrangedSubview(openButton) }
        links.addArrangedSubview(NSHostingView(rootView: TipLink()))
        actions.setHuggingPriority(.required, for: .horizontal)
        for control in actions.arrangedSubviews {
            control.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        }
        for view in [heading, actions, links, routeMap.controls] {
            view.translatesAutoresizingMaskIntoConstraints = false
            header.addSubview(view)
        }
        layout.orientation = .vertical
        layout.alignment = .leading
        layout.spacing = 0
        layout.translatesAutoresizingMaskIntoConstraints = false
        addSubview(layout)
        for view in [header, content, chart, metadataDetails] {
            view.translatesAutoresizingMaskIntoConstraints = false
            layout.addArrangedSubview(view)
            view.widthAnchor.constraint(equalTo: layout.widthAnchor).isActive = true
        }
        if let failure = openButton?.failure {
            failure.translatesAutoresizingMaskIntoConstraints = false
            layout.insertArrangedSubview(failure, at: 1)
            failure.widthAnchor.constraint(equalTo: layout.widthAnchor).isActive = true
        }
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(messageLabel)
        let mapHeight = content.heightAnchor.constraint(greaterThanOrEqualToConstant: 100)
        mapHeight.priority = .defaultHigh
        let controlsTop = routeMap.controls.topAnchor.constraint(equalTo: heading.bottomAnchor, constant: 10)
        controlsTop.priority = .defaultLow
        wideHeading = [
            heading.topAnchor.constraint(equalTo: actions.topAnchor),
            heading.trailingAnchor.constraint(equalTo: actions.leadingAnchor, constant: -16)
        ]
        narrowHeading = [
            heading.topAnchor.constraint(equalTo: links.bottomAnchor, constant: 8),
            heading.trailingAnchor.constraint(equalTo: actions.trailingAnchor)
        ]
        layoutHeading(width: frame.width)
        NSLayoutConstraint.activate([
            layout.leadingAnchor.constraint(equalTo: leadingAnchor),
            layout.trailingAnchor.constraint(equalTo: trailingAnchor),
            layout.topAnchor.constraint(equalTo: topAnchor),
            layout.bottomAnchor.constraint(equalTo: bottomAnchor),
            heading.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 20),
            actions.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -20),
            actions.topAnchor.constraint(equalTo: header.topAnchor, constant: 16),
            links.trailingAnchor.constraint(equalTo: actions.trailingAnchor),
            links.topAnchor.constraint(equalTo: actions.bottomAnchor, constant: 5),
            controlsTop,
            routeMap.controls.topAnchor.constraint(greaterThanOrEqualTo: heading.bottomAnchor, constant: 10),
            routeMap.controls.topAnchor.constraint(greaterThanOrEqualTo: links.bottomAnchor, constant: 10),
            routeMap.controls.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 20),
            routeMap.controls.trailingAnchor.constraint(lessThanOrEqualTo: header.trailingAnchor, constant: -20),
            routeMap.controls.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -12),
            detailsLabel.widthAnchor.constraint(equalTo: heading.widthAnchor),
            titleLabel.widthAnchor.constraint(equalTo: heading.widthAnchor),
            filenameLabel.widthAnchor.constraint(equalTo: heading.widthAnchor),
            messageLabel.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            messageLabel.centerYAnchor.constraint(equalTo: content.centerYAnchor),
            messageLabel.widthAnchor.constraint(lessThanOrEqualTo: content.widthAnchor, multiplier: 0.8),
            mapHeight
        ])
        metadataDetails.limitHeight(relativeTo: self)
        loading(filename: "Route")
        showMessage("Select a FIT, GPX, TCX, or KML file to preview its route.")
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        layoutHeading(width: newSize.width)
    }

    private func layoutHeading(width: CGFloat) {
        let narrow = width < 540
        let active = narrow ? narrowHeading : wideHeading
        guard active.first?.isActive == false else { return }
        NSLayoutConstraint.deactivate(narrow ? wideHeading : narrowHeading)
        NSLayoutConstraint.activate(active)
    }

    func setTerrainActive(_ active: Bool) { routeMap.terrainActive = active }

    override func updateLayer() {
        layer?.backgroundColor = NSColor.textBackgroundColor.cgColor
    }

    private func setHeading(_ name: String) {
        titleLabel.stringValue = name
        titleLabel.toolTip = name
    }

    func loading(filename: String) {
        openButton?.setFile(nil)
        if content.editing { toggleFrame() }
        content.prepare(nil, url: nil)
        setHeading(filename)
        filenameLabel.stringValue = ""
        filenameLabel.isHidden = true
        detailsLabel.stringValue = ""
        resetMetadata()
        showMessage("Reading recorded route…")
    }

    func display(_ summary: RouteSummary, url: URL? = nil, editing: Bool = false) {
        content.fileAccess.dismiss()
        openButton?.setFile(url)
        if content.editing { toggleFrame() }
        setHeading(summary.metadata.name ?? summary.filename)
        filenameLabel.stringValue = summary.filename
        filenameLabel.isHidden = summary.metadata.name == nil
        detailsLabel.stringValue = SummaryFormatter.details(for: summary)
        chart.display(summary)
        metadataDetails.display(MetadataFormatter.sections(for: summary))
        guard summary.hasMapContent else {
            showMessage("No GPS route in this file.\nIndoor activities, settings, and summary files may contain no positions.")
            return
        }
        messageLabel.isHidden = true
        routeMap.isHidden = false
        fitButton.isEnabled = true
        frameButton.isEnabled = true
        content.prepare(summary, url: url)
        if editing { toggleFrame() }
        layoutSubtreeIfNeeded()
        routeMap.display(summary)
    }

    func showError(_ error: Error, retry: (() -> Void)? = nil) {
        openButton?.setFile(nil)
        detailsLabel.stringValue = ""
        resetMetadata()
        showMessage(error.localizedDescription)
        if let issue = error as? RouteFileAccess, let retry {
            messageLabel.isHidden = true
            content.fileAccess.present(issue, in: content, retry: retry)
        }
    }

    private func resetMetadata() {
        chart.display(nil)
        metadataDetails.reset()
    }

    private func showMessage(_ message: String) {
        content.fileAccess.dismiss()
        routeMap.reset()
        routeMap.isHidden = true
        fitButton.isEnabled = false
        frameButton.isEnabled = false
        messageLabel.stringValue = message
        messageLabel.isHidden = false
    }

    @objc private func fitRoute() { routeMap.fitRoute() }

    @objc func toggleFrame() {
        guard frameButton.isEnabled else { return }
        let editing = !content.editing
        let inspection: [NSView] = [filenameLabel, detailsLabel, chart, metadataDetails]
        if editing { inspectionVisibility = inspection.map(\.isHidden) }
        for (index, view) in inspection.enumerated() {
            view.isHidden = editing || inspectionVisibility[index]
        }
        frameButton.title = editing ? "Preview" : "Frame & Save"
        content.setEditing(editing)
    }
}
