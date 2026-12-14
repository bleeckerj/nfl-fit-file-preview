import AppKit

final class FrameNameField: NSTextField {
    private(set) var popover: NSPopover?
    var onEdit: ((String) -> Void)?
    private var usesPopover = false

    // Quick Look can select text in the remote view while the host still handles typing.
    func useQuickLookEditor() {
        usesPopover = true
        isEditable = false
        isSelectable = false
        setAccessibilityRole(.button)
    }

    override var acceptsFirstResponder: Bool { !usesPopover && super.acceptsFirstResponder }

    override func accessibilityPerformPress() -> Bool {
        guard usesPopover else { return super.accessibilityPerformPress() }
        guard isEnabled else { return false }
        showEditor()
        return true
    }

    override func mouseDown(with event: NSEvent) {
        guard usesPopover else {
            super.mouseDown(with: event)
            return
        }
        showEditor()
    }

    private func showEditor() {
        guard isEnabled, window != nil, popover?.isShown != true else { return }
        let original = stringValue
        let editor = NameEditor()
        editor.input.stringValue = original
        editor.changed = { [weak self] value in
            guard let self else { return }
            stringValue = value
            onEdit?(value)
        }
        let popover = NSPopover()
        editor.finish = { [weak self, weak editor] cancel in
            if cancel { editor?.changed?(original) }
            self?.dismissEditor()
        }
        popover.contentViewController = editor
        popover.behavior = .transient
        popover.animates = false
        self.popover = popover
        popover.show(relativeTo: bounds, of: self, preferredEdge: .minX)
    }

    func dismissEditor() {
        let open = popover
        popover = nil
        open?.close()
    }
}

private final class NameEditor: NSViewController, NSTextFieldDelegate {
    let input = NSTextField(string: "")
    var changed: ((String) -> Void)?
    var finish: ((Bool) -> Void)?

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 294, height: 46))
        input.frame = view.bounds.insetBy(dx: 12, dy: 12)
        input.setAccessibilityLabel("Route name")
        input.delegate = self
        view.addSubview(input)
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        input.window?.makeFirstResponder(input)
        input.selectText(nil)
    }

    func controlTextDidChange(_ obj: Notification) { changed?(input.stringValue) }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        switch command {
        case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertTab(_:)),
             #selector(NSResponder.insertBacktab(_:)): finish?(false)
        case #selector(NSResponder.cancelOperation(_:)): finish?(true)
        default: return false
        }
        return true
    }
}
