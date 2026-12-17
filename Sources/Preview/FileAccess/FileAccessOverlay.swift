import SwiftUI

/// One recovery action belongs to exactly one preview or export attempt.
@MainActor
final class FileAccessOverlay {
    private weak var panel: NSHostingView<FileAccessHelp>?
    private var generation = 0

    func present(_ issue: RouteFileAccess, in parent: NSView, retry: @escaping () -> Void) {
        dismiss()
        let help = FileAccessHelp(issue: issue, retry: { [weak self, generation] in
            guard let self, self.generation == generation else { return }
            self.dismiss()
            retry()
        }, cancel: { [weak self, generation] in
            guard self?.generation == generation else { return }
            self?.dismiss()
        })
        let host = NSHostingView(rootView: help)
        host.sizingOptions = []
        host.frame = parent.bounds
        host.autoresizingMask = [.width, .height]
        parent.addSubview(host)
        panel = host
    }

    func dismiss() {
        panel?.removeFromSuperview()
        panel = nil
        generation += 1
    }
}
