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
        slider.doubleValue = initial
        changed()
    }

    @objc private func changed() {
        slider.doubleValue = (slider.doubleValue * 10).rounded() / 10
        readout.stringValue = String(format: "Height %.1f×", value)
        onChange?(value)
    }
}
