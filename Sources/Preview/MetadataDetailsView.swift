import AppKit

final class MetadataDetailsView: NSView {
    private let button = NSButton(title: "Show details", target: nil, action: nil)
    private let scroll = NSScrollView()
    private let text = NSTextView()
    private var expanded = false
    private var scrollHeight: NSLayoutConstraint!

    override init(frame: NSRect) {
        super.init(frame: frame)
        button.isBordered = false
        button.alignment = .left
        button.target = self
        button.action = #selector(toggleDetails)
        button.setAccessibilityHelp("Expand route metadata and sensor summaries")
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        text.isEditable = false
        text.isSelectable = true
        text.drawsBackground = false
        text.isVerticallyResizable = true
        text.isHorizontallyResizable = false
        text.minSize = .zero
        text.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        text.autoresizingMask = [.width]
        text.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        text.textContainer?.widthTracksTextView = true
        text.textContainerInset = NSSize(width: 4, height: 4)
        text.setAccessibilityLabel("Route metadata and sensor summaries")
        scroll.documentView = text
        for view in [button, scroll] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        scrollHeight = scroll.heightAnchor.constraint(equalToConstant: 0)
        scrollHeight.priority = .defaultHigh
        NSLayoutConstraint.activate([
            button.topAnchor.constraint(equalTo: topAnchor),
            button.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            button.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -16),
            button.heightAnchor.constraint(equalToConstant: 26),
            scroll.topAnchor.constraint(equalTo: button.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 0), scrollHeight
        ])
        reset()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func limitHeight(relativeTo view: NSView) {
        scroll.heightAnchor.constraint(lessThanOrEqualTo: view.heightAnchor, multiplier: 0.28).isActive = true
    }

    func display(_ sections: [MetadataSection]) {
        reset()
        isHidden = sections.isEmpty
        let output = NSMutableAttributedString()
        for (index, section) in sections.enumerated() {
            if index > 0 { output.append(NSAttributedString(string: "\n")) }
            output.append(NSAttributedString(string: section.title + "\n", attributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: NSColor.labelColor
            ]))
            for row in section.rows {
                output.append(NSAttributedString(string: row.label + ": ", attributes: [
                    .font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.secondaryLabelColor
                ]))
                output.append(NSAttributedString(string: row.value + "\n", attributes: [
                    .font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.labelColor
                ]))
            }
        }
        text.textStorage?.setAttributedString(output)
        text.setSelectedRange(NSRange(location: 0, length: 0))
        text.scrollToBeginningOfDocument(nil)
    }

    func reset() {
        expanded = false
        button.title = "Show details"
        scroll.isHidden = true
        scrollHeight.constant = 0
        text.string = ""
        isHidden = true
    }

    @objc private func toggleDetails() {
        expanded.toggle()
        scroll.isHidden = !expanded
        scrollHeight.constant = expanded ? 180 : 0
        button.title = expanded ? "Hide details" : "Show details"
    }
}
