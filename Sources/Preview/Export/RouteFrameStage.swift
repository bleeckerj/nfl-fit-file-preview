import AppKit
import UniformTypeIdentifiers

final class RouteFrameStage: NSView {
    let map: RouteMapContainer
    let settings = FrameSettingsView()
    private let sidebar = NSScrollView()
    private let footer = FrameFooter()
    private var revision = 0
    private var source: URL?
    let fileAccess = FileAccessOverlay()
    var editing: Bool { !sidebar.isHidden }

    init(resources: MapLibreResources) {
        map = RouteMapContainer(resources: resources)
        super.init(frame: .zero)
        sidebar.documentView = settings
        sidebar.drawsBackground = false
        sidebar.hasVerticalScroller = true
        sidebar.autohidesScrollers = true
        sidebar.isHidden = true
        footer.isHidden = true
        map.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
        for view in [map, footer, sidebar] { addSubview(view) }
        settings.onChange = { [weak self] frame in
            guard let self, editing else { return }
            revision += 1
            footer.model = frame
            map.setExportSize(frame.viewSize)
            needsLayout = true
        }
        settings.onRotate = { [weak map] in map?.rotateTerrain($0) }
        settings.trace.onWidth = { [weak map] in map?.trace.width = $0 }
        settings.trace.onColor = { [weak map] in map?.trace.color = $0 }
        map.onTraceChange = { [weak self] stroke in
            guard let self else { return }
            settings.trace.display(stroke)
            revision += 1
            settings.status.stringValue = ""
        }
        settings.save.target = self
        settings.save.action = #selector(save)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func prepare(_ summary: RouteSummary?, url: URL?) {
        setEditing(false)
        map.trace = RouteTrace()
        source = url
        settings.display(summary.map(RouteFrame.init))
    }

    func setEditing(_ active: Bool) {
        fileAccess.dismiss()
        if !active { settings.name.dismissEditor() }
        revision += 1
        sidebar.isHidden = !active
        footer.isHidden = !active
        footer.model = active ? settings.settings : nil
        map.setExportSize(footer.model?.viewSize)
        settings.showTerrain(map.showsTerrain)
        settings.status.stringValue = ""
        if active { map.setCursor(nil) } else { settings.trace.well.deactivate() }
        needsLayout = true
    }

    override func layout() {
        super.layout()
        guard bounds.width >= 100, bounds.height >= 1 else { return }
        guard editing, let frame = footer.model else { map.frame = bounds; return }
        let width: CGFloat = bounds.width >= 750 ? 254 : 221
        sidebar.frame = NSRect(x: bounds.maxX - width - 16, y: 6, width: width, height: max(1, bounds.height - 12))
        let h = max(354, sidebar.contentSize.height)
        settings.frame = NSRect(x: 0, y: 0, width: sidebar.contentSize.width, height: h)
        let area = NSRect(x: 12, y: 12, width: max(1, sidebar.frame.minX - 28), height: max(1, bounds.height - 24))
        let size = frame.outputSize
        let scale = min(area.width / size.width, area.height / size.height)
        let x = area.midX - size.width * scale / 2
        let y = area.midY - size.height * scale / 2
        footer.frame = NSRect(x: x, y: y, width: size.width * scale, height: frame.footerHeight * scale)
        map.frame = NSRect(x: x, y: footer.frame.maxY, width: size.width * scale, height: frame.viewSize.height * scale)
    }

    func image() async throws -> Data {
        guard editing, let frame = settings.settings else { throw FrameError.changed }
        layoutSubtreeIfNeeded()
        let request = revision
        let size = map.bounds.size
        let snapshot = try await map.capture(size: frame.viewSize)
        guard revision == request, map.bounds.size == size else { throw FrameError.changed }
        return try FrameDrawing.png(frame, map: snapshot)
    }

    @objc private func save() { savePNG() }

    private func savePNG(suggestedName: String? = nil) {
        guard editing, let frame = settings.settings, settings.save.isEnabled else { return }
        let request = revision
        settings.save.isEnabled = false
        report("Preparing PNG…")
        Task { @MainActor [self] in
            defer { settings.save.isEnabled = true }
            do {
                let data = try await image()
                guard revision == request, let window else { return }
                let panel = NSSavePanel()
                panel.allowedContentTypes = [.png]
                panel.canCreateDirectories = true
                panel.nameFieldStringValue = suggestedName ?? ((frame.summary.filename as NSString).deletingPathExtension + "-" +
                    frame.ratio.rawValue.replacingOccurrences(of: ":", with: "x") + ".png")
                let answer: NSApplication.ModalResponse
                if Bundle.main.bundleURL.pathExtension == "appex" {
                    answer = await panel.begin()
                } else {
                    answer = await panel.beginSheetModal(for: window)
                }
                guard revision == request else { return }
                guard answer == .OK, let url = panel.url else { report(""); return }
                try Self.write(data, to: url, source: source)
                report("Saved " + url.lastPathComponent)
            } catch let issue as RouteFileAccess {
                guard revision == request else { return }
                report("")
                fileAccess.present(issue, in: self) { [weak self] in
                    self?.savePNG(suggestedName: issue.file.lastPathComponent)
                }
            } catch {
                if revision == request { report(error.localizedDescription) }
            }
        }
    }

    static func write(_ data: Data, to url: URL, source: URL?) throws {
        guard url.pathExtension.lowercased() == "png",
              url.resolvingSymlinksInPath() != source?.resolvingSymlinksInPath() else { throw FrameError.invalidDestination }
        do { try data.write(to: url, options: .atomic) }
        catch { throw RouteFileAccess(error, at: url, operation: .save) ?? error }
    }

    private func report(_ text: String) {
        settings.status.stringValue = text
        settings.status.toolTip = text
    }
}

private final class FrameFooter: NSView {
    var model: RouteFrame? { didSet { needsDisplay = true } }
    override func draw(_ dirtyRect: NSRect) {
        if let model { FrameDrawing.footer(model, in: bounds) }
    }
}
