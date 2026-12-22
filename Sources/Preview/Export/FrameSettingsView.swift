import AppKit

final class FrameSettingsView: NSView, NSTextFieldDelegate {
    let ratio = NSSegmentedControl(labels: FrameRatio.allCases.map(\.rawValue), trackingMode: .selectOne,
                                   target: nil, action: nil)
    let sizing = NSSegmentedControl(labels: ["View", "Whole image"], trackingMode: .selectOne, target: nil, action: nil)
    let units = NSSegmentedControl(labels: ["Miles / feet", "km / meters"], trackingMode: .selectOne, target: nil, action: nil)
    let name = FrameNameField(string: "")
    let trace = TraceControls()
    let save = NSButton(title: "Save PNG…", target: nil, action: nil)
    let status = NSTextField(labelWithString: "")
    private let clear = NSButton(title: "Clear all", target: nil, action: nil)
    private let heading = NSTextField(labelWithString: "Include in image")
    private let rotation = NSSegmentedControl(labels: ["↶ 15°", "↷ 15°"], trackingMode: .momentary, target: nil, action: nil)
    private var checks: [FrameField: NSButton] = [:]
    private var values: [FrameField: NSTextField] = [:]
    private(set) var settings: RouteFrame?
    var onChange: ((RouteFrame) -> Void)?
    var onNameChange: ((String) -> Void)?
    var onRotate: ((Int) -> Void)?
    override var isFlipped: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        for (control, label) in [(ratio, "Aspect ratio"), (sizing, "Apply ratio to"), (units, "Units")] {
            control.segmentDistribution = .fillEqually
            control.setAccessibilityLabel(label)
            control.target = self
            control.action = #selector(updateSettings)
        }
        if let story = FrameRatio.allCases.firstIndex(of: .story) {
            ratio.setToolTip("Instagram Stories · 1080 × 1920 px with Whole image", forSegment: story)
        }
        sizing.setToolTip("Keep the view ratio and add the selected details below.", forSegment: 0)
        sizing.setToolTip("Fit the view and details within the selected ratio.", forSegment: 1)
        name.delegate = self
        name.onEdit = { [weak self] in self?.updateName($0) }
        name.setAccessibilityLabel("Route name")
        name.cell?.isScrollable = true
        name.lineBreakMode = .byTruncatingTail
        if Bundle.main.bundleURL.pathExtension == "appex" { name.useQuickLookEditor() }
        heading.font = .systemFont(ofSize: 12, weight: .semibold)
        clear.target = self
        clear.action = #selector(toggleAll)
        clear.bezelStyle = .rounded
        rotation.target = self
        rotation.action = #selector(rotateTerrain)
        rotation.setAccessibilityLabel("Rotate terrain")
        rotation.isHidden = true
        status.font = .systemFont(ofSize: 11)
        status.lineBreakMode = .byTruncatingTail
        status.alignment = .center
        save.bezelStyle = .rounded
        save.keyEquivalent = "s"
        save.keyEquivalentModifierMask = .command
        for control in [ratio, sizing, units, name, clear, heading, save, status, rotation] as [NSControl] {
            control.controlSize = .small
            addSubview(control)
        }
        save.controlSize = .regular
        addSubview(trace)
        for field in FrameField.allCases {
            let check = NSButton(checkboxWithTitle: field.rawValue, target: self, action: #selector(updateSettings))
            check.controlSize = .small
            checks[field] = check
            addSubview(check)
            guard field != .name, field != .graph else { continue }
            let label = NSTextField(labelWithString: "")
            label.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
            label.lineBreakMode = .byTruncatingTail
            label.textColor = .secondaryLabelColor
            label.alignment = .right
            values[field] = label
            addSubview(label)
        }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func layout() {
        super.layout()
        let width = bounds.width
        let step = max(23, min(31, (bounds.height - 55) / 13))
        func row(_ i: CGFloat, _ height: CGFloat = 23) -> NSRect {
            NSRect(x: 0, y: (step * i + (step - height) / 2).rounded(), width: width, height: height)
        }
        ratio.frame = row(0)
        sizing.frame = row(1)
        heading.frame = row(2, 16)
        clear.frame = NSRect(x: width - 80, y: row(2).minY, width: 80, height: 23)
        for (index, field) in FrameField.allCases.enumerated() {
            let r = row(CGFloat(index + 3), 19)
            let split: CGFloat = field == .name ? 64 : 103
            checks[field]?.frame = NSRect(x: 0, y: r.minY, width: field == .graph ? width : split, height: r.height)
            let valueRect = NSRect(x: split, y: r.minY, width: width - split, height: r.height)
            if field == .name { name.frame = valueRect }
            values[field]?.frame = valueRect.offsetBy(dx: 0, dy: 2)
        }
        units.frame = row(10)
        trace.frame = row(11, 20)
        rotation.frame = row(12)
        save.frame = NSRect(x: 0, y: bounds.height - 53, width: width, height: 30)
        status.frame = NSRect(x: 0, y: bounds.height - 20, width: width, height: 18)
    }

    func showTerrain(_ active: Bool) { rotation.isHidden = !active }

    func display(_ frame: RouteFrame?) {
        name.dismissEditor()
        settings = frame
        trace.well.deactivate()
        trace.isHidden = frame?.summary.hasRouteLine != true
        guard let frame else { name.stringValue = ""; return }
        ratio.selectedSegment = FrameRatio.allCases.firstIndex(of: frame.ratio) ?? 1
        sizing.selectedSegment = frame.lockView ? 0 : 1
        units.selectedSegment = frame.metric ? 1 : 0
        name.stringValue = frame.name
        let available = frame.available
        for (field, button) in checks {
            button.isEnabled = available.contains(field)
            button.state = frame.fields.contains(field) ? .on : .off
            button.toolTip = button.isEnabled ? nil : "Unavailable in this file"
        }
        updateSettings()
    }

    @objc private func rotateTerrain() { onRotate?(rotation.selectedSegment == 0 ? -15 : 15) }
    @objc private func toggleAll() {
        let enable = settings?.fields.isEmpty == true
        for button in checks.values { button.state = enable && button.isEnabled ? .on : .off }
        updateSettings()
    }

    func controlTextDidChange(_ obj: Notification) {
        updateName(name.currentEditor()?.string ?? name.stringValue)
    }

    private func updateName(_ value: String) {
        guard var frame = settings, frame.name != value else { return }
        frame.name = value
        settings = frame
        onNameChange?(frame.value(.name) ?? frame.summary.filename)
        status.stringValue = ""
        onChange?(frame)
    }

    @objc private func updateSettings() {
        guard var frame = settings, FrameRatio.allCases.indices.contains(ratio.selectedSegment) else { return }
        let selected = FrameRatio.allCases[ratio.selectedSegment]
        // Include the footer in a Story by default. An explicit View choice still works.
        if selected == .story && frame.ratio != .story { sizing.selectedSegment = 1 }
        frame.ratio = selected
        frame.lockView = sizing.selectedSegment == 0
        frame.metric = units.selectedSegment == 1
        frame.fields = Set(checks.compactMap { field, button in button.state == .on ? field : nil })
        if !frame.fields.contains(.name) { name.dismissEditor() }
        name.isEnabled = frame.fields.contains(.name)
        for (field, label) in values {
            label.stringValue = frame.value(field) ?? "Unavailable"
            label.toolTip = label.stringValue
        }
        clear.title = frame.fields.isEmpty ? "Select all" : "Clear all"
        status.stringValue = ""
        save.title = "Save PNG…   " + frame.dimensions
        settings = frame
        onChange?(frame)
    }
}
