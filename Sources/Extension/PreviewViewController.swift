import AppKit
import QuickLookUI
import OSLog

@MainActor
final class PreviewViewController: NSViewController, @preconcurrency QLPreviewingController {
    private var decodeTask: Task<RouteSummary, Error>?
    private var generation = 0
    private let logger = Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "PreviewLifecycle")
    private var preview: RoutePreviewView { view as! RoutePreviewView }

    override func loadView() {
        view = RoutePreviewView(frame: NSRect(x: 0, y: 0, width: 900, height: 620),
                                openRoute: MapResourceConnection.openRoute)
        preferredContentSize = NSSize(width: 900, height: 620)
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        preview.setTerrainActive(true)
    }

    override func viewDidDisappear() {
        preview.setTerrainActive(false)
        super.viewDidDisappear()
    }

    func preparePreviewOfFile(at url: URL, completionHandler handler: @escaping (Error?) -> Void) {
        decodeTask?.cancel()
        generation += 1
        let requestGeneration = generation
        logger.notice("Preparing \(url.pathExtension.lowercased(), privacy: .public) preview, request \(requestGeneration, privacy: .public)")
        preview.loading(filename: url.lastPathComponent)
        let task = Task.detached(priority: .userInitiated) { try RouteFileDecoder.decode(url: url) }
        decodeTask = task
        Task { [weak self] in
            do {
                let summary = try await task.value
                guard let self, requestGeneration == self.generation else {
                    handler(CancellationError())
                    return
                }
                self.preview.display(summary, url: url)
                #if DEBUG
                if MapboxStore.shared.activeToken != nil {
                    self.logger.notice("Shared Mapbox imagery available")
                }
                #endif
                self.logger.notice("Prepared preview, request \(requestGeneration, privacy: .public), points \(summary.segments.reduce(0) { $0 + $1.count }, privacy: .public)")
                self.decodeTask = nil
                handler(nil)
            } catch {
                guard let self, requestGeneration == self.generation else {
                    handler(CancellationError())
                    return
                }
                self.decodeTask = nil
                if error is CancellationError {
                    handler(error)
                } else {
                    let failure = error as NSError
                    self.logger.error("Preview decode failed: \(failure.domain, privacy: .public), code \(failure.code, privacy: .public)")
                    // A successful completion lets Quick Look display our readable error state.
                    self.preview.showError(error) { [weak self] in
                        guard let self, requestGeneration == self.generation else { return }
                        self.preparePreviewOfFile(at: url) { _ in }
                    }
                    handler(nil)
                }
            }
        }
    }

    deinit { decodeTask?.cancel() }
}
