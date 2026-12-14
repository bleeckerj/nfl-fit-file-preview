import AppKit

final class ActivityChartView: NSView {
    private let picker = NSPopUpButton(frame: .zero, pullsDown: false)
    private let readout = NSTextField(labelWithString: "")
    private let previewName = NSTextField(labelWithString: "FIT File Preview")
    private let plot = ActivityChartPlot()
    private lazy var minimumHeight = heightAnchor.constraint(greaterThanOrEqualToConstant: 60)
    private lazy var preferredHeight = heightAnchor.constraint(equalToConstant: 110)
    private var data = ActivityChartData()
    private var selectedIndex: Int?
    private var pinnedIndex: Int?
    var onCursorChange: ((RouteCoordinate?) -> Void)?
    var onPin: ((RouteCoordinate?) -> Void)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        picker.controlSize = .small
        picker.target = self
        picker.action = #selector(changeMetric)
        picker.setAccessibilityLabel("Chart metric")
        readout.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        readout.lineBreakMode = .byTruncatingTail
        readout.textColor = .secondaryLabelColor
        readout.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        readout.setContentHuggingPriority(.init(249), for: .horizontal)
        previewName.font = .systemFont(ofSize: 15, weight: .semibold)
        previewName.textColor = .labelColor
        previewName.setContentCompressionResistancePriority(.required, for: .horizontal)
        let header = NSStackView(views: [picker, readout, previewName])
        header.spacing = 12
        header.alignment = .centerY
        for view in [header, plot] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        preferredHeight.priority = .defaultHigh
        NSLayoutConstraint.activate([
            minimumHeight, preferredHeight,
            header.topAnchor.constraint(equalTo: topAnchor, constant: 5),
            header.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            header.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            plot.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 4),
            plot.bottomAnchor.constraint(equalTo: bottomAnchor),
            plot.leadingAnchor.constraint(equalTo: leadingAnchor),
            plot.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])
        plot.onSelect = { [weak self] index in self?.select(index) }
        plot.onLeave = { [weak self] in self?.select(self?.pinnedIndex) }
        plot.onPin = { [weak self] in self?.pinSelection() }
        display(nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func display(_ summary: RouteSummary?) {
        data = ActivityChartData(samples: summary?.profile ?? [], usesDistance: summary?.start != nil)
        selectedIndex = nil
        pinnedIndex = nil
        picker.removeAllItems()
        picker.addItems(withTitles: data.availableMetrics.map(\.rawValue))
        let hasMetrics = !data.availableMetrics.isEmpty
        previewName.isHidden = summary?.hasMapContent != true
        picker.isHidden = !hasMetrics
        plot.isHidden = !hasMetrics
        minimumHeight.constant = hasMetrics ? 60 : 30
        preferredHeight.constant = hasMetrics ? 110 : 30
        isHidden = !hasMetrics && previewName.isHidden
        changeMetric()
        select(nil)
    }

    @objc private func changeMetric() {
        guard let metric = data.availableMetrics.first(where: { $0.rawValue == picker.selectedItem?.title }) else {
            plot.clear()
            return
        }
        plot.display(data.series(metric), metric: metric, extent: data.extent, usesDistance: data.usesDistance)
        plot.updateSelection(selectedIndex.flatMap { data.positions[$0] }, sampleIndex: selectedIndex)
    }

    private func select(_ index: Int?) {
        selectedIndex = index
        plot.updateSelection(index.flatMap { data.positions[$0] }, sampleIndex: index)
        guard let index, let position = data.positions[index] else {
            readout.stringValue = ""
            onCursorChange?(nil)
            return
        }
        let sample = data.samples[index]
        let values = ProfileMetric.allCases.compactMap { metric in sample.value(for: metric).map { metric.text($0) } }
        readout.stringValue = ([chartAxisValue(position, usesDistance: data.usesDistance)] + values).joined(separator: " · ")
        plot.setAccessibilityValue(readout.stringValue)
        onCursorChange?(sample.coordinate)
    }

    private func pinSelection() {
        guard let selectedIndex else { return }
        pinnedIndex = selectedIndex
        onPin?(data.samples[selectedIndex].coordinate)
    }
}

func chartAxisValue(_ value: Double, usesDistance: Bool) -> String {
    if usesDistance { return MetadataFormatter.length(value) }
    let seconds = Int(value.rounded())
    if seconds >= 3600 { return String(format: "%d:%02d:%02d", seconds / 3600, (seconds / 60) % 60, seconds % 60) }
    return String(format: "%d:%02d", seconds / 60, seconds % 60)
}

private extension ProfileMetric {
    var color: NSColor {
        switch self {
        case .elevation: .systemBlue
        case .power: .systemPurple
        case .heartRate: .systemRed
        }
    }

    func text(_ value: Double) -> String {
        switch self {
        case .elevation: MetadataFormatter.length(value, elevation: true)
        case .power: value.formatted(.number.precision(.fractionLength(0))) + " W"
        case .heartRate: value.formatted(.number.precision(.fractionLength(0))) + " bpm"
        }
    }
}

final class ActivityChartPlot: NSView {
    private var series = ActivityChartData.Series()
    private var metric = ProfileMetric.elevation
    private var extent = 0.0
    private var usesDistance = false
    private var position: Double?
    private var sampleIndex: Int?
    private var tracking: NSTrackingArea?
    private var drawingPaths: [NSBezierPath]?
    private var plot: NSRect { NSRect(x: 70, y: 4, width: max(1, bounds.width - 88), height: max(1, bounds.height - 28)) }
    var onSelect: ((Int) -> Void)?
    var onLeave: (() -> Void)?
    var onPin: (() -> Void)?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    func display(_ series: ActivityChartData.Series, metric: ProfileMetric, extent: Double, usesDistance: Bool) {
        self.series = series
        self.metric = metric
        self.extent = extent
        self.usesDistance = usesDistance
        setAccessibilityElement(true)
        setAccessibilityRole(.slider)
        setAccessibilityLabel(metric.rawValue + (usesDistance ? " by distance" : " by elapsed time"))
        drawingPaths = nil
        needsDisplay = true
    }

    func clear() { display(ActivityChartData.Series(), metric: .elevation, extent: 0, usesDistance: false) }

    func updateSelection(_ position: Double?, sampleIndex: Int?) {
        self.position = position
        self.sampleIndex = sampleIndex
        if position == nil { setAccessibilityValue("") }
        needsDisplay = true
    }

    override func setFrameSize(_ newSize: NSSize) {
        if newSize != frame.size { drawingPaths = nil }
        super.setFrameSize(newSize)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.activeInKeyWindow, .mouseMoved, .mouseEnteredAndExited, .inVisibleRect],
                                  owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseExited(with event: NSEvent) { onLeave?() }
    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if plot.contains(point) { scrub(at: point.x) } else { onLeave?() }
    }
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        scrub(at: convert(event.locationInWindow, from: nil).x)
        onPin?()
    }
    override func mouseDragged(with event: NSEvent) {
        scrub(at: convert(event.locationInWindow, from: nil).x)
        onPin?()
    }

    private func scrub(at x: Double) {
        let requested = min(1, max(0, (x - plot.minX) / plot.width)) * extent
        if let index = series.nearest(to: requested) { onSelect?(series.points[index].sampleIndex) }
    }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 123: _ = step(-1)
        case 124: _ = step(1)
        case 36, 76:
            if position == nil { _ = step(1) }
            onPin?()
        default: super.keyDown(with: event)
        }
    }

    override func accessibilityPerformIncrement() -> Bool { step(1) }
    override func accessibilityPerformDecrement() -> Bool { step(-1) }

    private func step(_ direction: Int) -> Bool {
        guard !series.points.isEmpty else { return false }
        let index: Int
        if let position, let sampleIndex {
            var next = series.insertionIndex(at: position)
            while next < series.points.count && series.points[next].sampleIndex < sampleIndex { next += 1 }
            index = next + (next < series.points.count && series.points[next].sampleIndex == sampleIndex
                            ? direction : min(0, direction))
        } else { index = direction > 0 ? 0 : series.points.count - 1 }
        onSelect?(series.points[min(series.points.count - 1, max(0, index))].sampleIndex)
        return true
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.textBackgroundColor.setFill()
        bounds.fill()
        guard !series.points.isEmpty else { return }
        let rect = plot
        let padding = max(1, (series.maximum - series.minimum) * 0.08)
        let lower = series.minimum - padding
        let range = series.maximum + padding - lower
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 10),
                                                        .foregroundColor: NSColor.secondaryLabelColor]
        (metric.text(series.maximum) as NSString).draw(at: NSPoint(x: 8, y: rect.minY), withAttributes: attributes)
        (metric.text(series.minimum) as NSString).draw(at: NSPoint(x: 8, y: rect.maxY - 12), withAttributes: attributes)
        (chartAxisValue(0, usesDistance: usesDistance) as NSString)
            .draw(at: NSPoint(x: rect.minX, y: rect.maxY + 4), withAttributes: attributes)
        let end = chartAxisValue(extent, usesDistance: usesDistance) as NSString
        end.draw(at: NSPoint(x: rect.maxX - end.size(withAttributes: attributes).width,
                             y: rect.maxY + 4), withAttributes: attributes)
        NSColor.separatorColor.setStroke()
        NSBezierPath.strokeLine(from: NSPoint(x: rect.minX, y: rect.maxY), to: NSPoint(x: rect.maxX, y: rect.maxY))
        if drawingPaths == nil {
            drawingPaths = series.segments.map { segment in
                let path = NSBezierPath()
                path.lineWidth = 1.5
                let points = ElevationChartGeometry.reduced(series.points[segment], extent: extent,
                    columns: Int(rect.width), position: \.position, value: \.value)
                for (index, point) in points.enumerated() {
                    let x = rect.minX + point.position / max(1, extent) * rect.width
                    let y = rect.maxY - (point.value - lower) / range * rect.height
                    if points.count == 1 { path.appendOval(in: NSRect(x: x - 1.5, y: y - 1.5, width: 3, height: 3)) }
                    else if index == 0 { path.move(to: NSPoint(x: x, y: y)) }
                    else { path.line(to: NSPoint(x: x, y: y)) }
                }
                return path
            }
        }
        metric.color.setStroke()
        drawingPaths?.forEach { $0.stroke() }
        if let position {
            let x = rect.minX + position / max(1, extent) * rect.width
            NSColor.labelColor.setStroke()
            NSBezierPath.strokeLine(from: NSPoint(x: x, y: rect.minY), to: NSPoint(x: x, y: rect.maxY))
        }
    }
}
