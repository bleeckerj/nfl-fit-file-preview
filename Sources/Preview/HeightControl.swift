import AppKit

final class HeightControl: NSStackView {
    private let readout = NSTextField(labelWithString: "")
    private let slider = NSSlider(value: 1, minValue: 1, maxValue: 3, target: nil, action: nil)
    private let initial: Double
    var onChange: ((Double) -> Void)?
    var value: Double { slider.doubleValue }

    init(name: String, initial: Double, width: CGFloat, fontSize: CGFloat = NSFont.systemFontSize) {
        self.initial = initial
        super.init(frame: .zero)
        spacing = 6
        readout.font = .monospacedDigitSystemFont(ofSize: fontSize, weight: .regular)
        readout.stringValue = "Height 1.15×"
        readout.widthAnchor.constraint(equalToConstant: ceil(readout.intrinsicContentSize.width)).isActive = true
        slider.widthAnchor.constraint(equalToConstant: width).isActive = true
        slider.setAccessibilityLabel(name)
        slider.target = self
        slider.action = #selector(changed)
        slider.isContinuous = true
        addArrangedSubview(readout)
        addArrangedSubview(slider)
        reset()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func reset() {
        display(initial)
        onChange?(value)
    }

    func display(_ height: Double, unavailableReason: String? = nil) {
        slider.isEnabled = unavailableReason == nil
        slider.toolTip = unavailableReason
        slider.setAccessibilityHelp(unavailableReason)
        readout.textColor = slider.isEnabled ? .labelColor : .disabledControlTextColor
        slider.doubleValue = height
        let format = height * 10 == (height * 10).rounded() ? "Height %.1f×" : "Height %.2f×"
        readout.stringValue = String(format: format, value)
    }

    @objc private func changed() {
        display((value * 10).rounded() / 10)
        onChange?(value)
    }
}
