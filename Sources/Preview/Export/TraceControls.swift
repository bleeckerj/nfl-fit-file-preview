import AppKit

final class TraceControls: NSView {
    let slider = NSSlider(value: 4, minValue: 0.5, maxValue: 12, target: nil, action: nil)
    let well = NSColorWell()
    private let label = NSTextField(labelWithString: "Trace")
    private let readout = NSTextField(labelWithString: "")
    var onWidth: ((Double) -> Void)?
    var onColor: ((NSColor) -> Void)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        label.font = .systemFont(ofSize: 11)
        readout.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        readout.alignment = .right
        slider.target = self
        slider.action = #selector(changeWidth)
        slider.isContinuous = true
        slider.setAccessibilityLabel("Trace width in points")
        slider.toolTip = "Trace width"
        well.colorWellStyle = .minimal
        well.supportsAlpha = false
        well.target = self
        well.action = #selector(changeColor)
        well.setAccessibilityLabel("Trace color")
        well.toolTip = "Trace color"
        for control in [label, slider, readout, well] as [NSControl] {
            control.controlSize = .small
            addSubview(control)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func layout() {
        super.layout()
        let width = bounds.width
        label.frame = NSRect(x: 0, y: 2, width: 34, height: 16)
        slider.frame = NSRect(x: 38, y: 0, width: max(0, width - 120), height: 20)
        readout.frame = NSRect(x: width - 80, y: 2, width: 44, height: 16)
        well.frame = NSRect(x: width - 28, y: 0, width: 28, height: 20)
    }

    func display(_ stroke: TraceStroke) {
        slider.doubleValue = stroke.width
        readout.stringValue = String(format: "%.1f pt", stroke.width)
        if well.color != stroke.color { well.color = stroke.color }
    }

    @objc private func changeWidth() { onWidth?((slider.doubleValue * 10).rounded() / 10) }
    @objc private func changeColor() {
        guard let rgb = well.color.usingColorSpace(.sRGB) else { return }
        onColor?(rgb.withAlphaComponent(1))
    }
}
