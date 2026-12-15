import AppKit

@MainActor
final class RouteOpenButton: NSButton {
    typealias Open = (URL, @escaping (Bool) -> Void) -> Void
    private let open: Open
    private var selection = 0
    private var file: URL?
    let failure = NSTextField(wrappingLabelWithString:
        "Couldn’t open the route. In Finder, Control-click the file and choose Open With → FIT Preview.")

    init(open: @escaping Open) {
        self.open = open
        super.init(frame: .zero)
        title = "Open with FIT Preview"
        bezelStyle = .rounded
        target = self
        action = #selector(openFile)
        failure.font = .systemFont(ofSize: 12)
        failure.alignment = .center
        setFile(nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func setFile(_ url: URL?) {
        selection += 1
        file = url?.isFileURL == true ? url : nil
        isEnabled = file != nil
        failure.isHidden = true
        toolTip = file.map { "Open \($0.lastPathComponent) in the FIT Preview editor" }
    }

    @objc private func openFile() {
        guard isEnabled, let file else { return }
        isEnabled = false
        failure.isHidden = true
        open(file) { [weak self, selection] opened in
            guard let self, self.selection == selection else { return }
            self.isEnabled = true
            self.failure.isHidden = opened
        }
    }
}
