import AppKit

final class RoutePreviewView: NSView {
    private let titleLabel = NSTextField(labelWithString: "Route")
    private let filenameLabel = NSTextField(labelWithString: "")
    private let detailsLabel = NSTextField(wrappingLabelWithString: "")
    private let messageLabel = NSTextField(wrappingLabelWithString: "")
    private let fitButton = NSButton(title: "Fit Route", target: nil, action: nil)
    private let routeMap = RouteMapContainer()
    private let chart = ActivityChartView()
    private let metadataDetails = MetadataDetailsView()
    private let content = NSView()
    private let layout = NSStackView()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        titleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        titleLabel.lineBreakMode = .byTruncatingMiddle
        filenameLabel.font = .systemFont(ofSize: 11)
        filenameLabel.textColor = .secondaryLabelColor
        filenameLabel.lineBreakMode = .byTruncatingMiddle
        detailsLabel.font = .systemFont(ofSize: 12)
        detailsLabel.textColor = .secondaryLabelColor
        messageLabel.alignment = .center
        messageLabel.font = .systemFont(ofSize: 15)
        messageLabel.textColor = .secondaryLabelColor
        fitButton.bezelStyle = .rounded
        fitButton.target = self
        fitButton.action = #selector(fitRoute)
        fitButton.setAccessibilityHelp("Show the entire recorded route")
        chart.onCursorChange = { [weak routeMap] coordinate in routeMap?.setCursor(coordinate) }
        chart.onPin = { [weak routeMap] coordinate in routeMap?.setPinned(coordinate) }
        routeMap.onModeChange = { [weak fitButton] showsTerrain in
            fitButton?.title = showsTerrain ? "Reset View" : "Fit Route"
            fitButton?.setAccessibilityHelp(showsTerrain ? "Restore the original terrain view" : "Show the entire recorded route")
        }
        let heading = NSStackView(views: [titleLabel, filenameLabel, detailsLabel])
        heading.orientation = .vertical
        heading.alignment = .leading
        heading.spacing = 5
        let header = NSView()
        let actions = NSStackView(views: [routeMap.mode, fitButton])
        actions.spacing = 8
        for view in [heading, actions, routeMap.controls] {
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
        for view in [routeMap, messageLabel] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }
        let chartHeight = chart.heightAnchor.constraint(equalToConstant: 110)
        chartHeight.priority = .defaultHigh
        let mapHeight = content.heightAnchor.constraint(greaterThanOrEqualToConstant: 100)
        mapHeight.priority = .defaultHigh
        NSLayoutConstraint.activate([
            layout.leadingAnchor.constraint(equalTo: leadingAnchor),
            layout.trailingAnchor.constraint(equalTo: trailingAnchor),
            layout.topAnchor.constraint(equalTo: topAnchor),
            layout.bottomAnchor.constraint(equalTo: bottomAnchor),
            heading.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 20),
            heading.topAnchor.constraint(equalTo: header.topAnchor, constant: 16),
            routeMap.controls.topAnchor.constraint(equalTo: heading.bottomAnchor, constant: 10),
            routeMap.controls.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 20),
            routeMap.controls.trailingAnchor.constraint(lessThanOrEqualTo: header.trailingAnchor, constant: -20),
            routeMap.controls.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -12),
            heading.trailingAnchor.constraint(equalTo: actions.leadingAnchor, constant: -16),
            detailsLabel.widthAnchor.constraint(equalTo: heading.widthAnchor),
            titleLabel.widthAnchor.constraint(equalTo: heading.widthAnchor),
            filenameLabel.widthAnchor.constraint(equalTo: heading.widthAnchor),
            actions.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -20),
            actions.topAnchor.constraint(equalTo: heading.topAnchor),
            routeMap.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            routeMap.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            routeMap.topAnchor.constraint(equalTo: content.topAnchor),
            routeMap.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            messageLabel.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            messageLabel.centerYAnchor.constraint(equalTo: content.centerYAnchor),
            messageLabel.widthAnchor.constraint(lessThanOrEqualTo: content.widthAnchor, multiplier: 0.8),
            chart.heightAnchor.constraint(greaterThanOrEqualToConstant: 60), chartHeight, mapHeight
        ])
        metadataDetails.limitHeight(relativeTo: self)
        loading(filename: "Route")
        showMessage("Select a FIT, GPX, TCX, or KML file to preview its route.")
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func setTerrainActive(_ active: Bool) { routeMap.terrainActive = active }

    override func updateLayer() {
        layer?.backgroundColor = NSColor.textBackgroundColor.cgColor
    }

    func loading(filename: String) {
        titleLabel.stringValue = filename
        titleLabel.toolTip = filename
        filenameLabel.stringValue = ""
        filenameLabel.isHidden = true
        detailsLabel.stringValue = ""
        resetMetadata()
        showMessage("Reading recorded route…")
    }

    func display(_ summary: RouteSummary) {
        titleLabel.stringValue = summary.metadata.name ?? summary.filename
        titleLabel.toolTip = titleLabel.stringValue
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
        routeMap.display(summary)
    }

    func showError(_ error: Error) {
        detailsLabel.stringValue = ""
        resetMetadata()
        showMessage(error.localizedDescription)
    }

    private func resetMetadata() {
        chart.display(nil)
        metadataDetails.reset()
    }

    private func showMessage(_ message: String) {
        routeMap.reset()
        routeMap.isHidden = true
        fitButton.isEnabled = false
        messageLabel.stringValue = message
        messageLabel.isHidden = false
    }

    @objc private func fitRoute() { routeMap.fitRoute() }
}
