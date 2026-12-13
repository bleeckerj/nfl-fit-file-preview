import AppKit

final class MapStylePicker: NSPopUpButton {
    private let statusItem = NSMenuItem()
    private let settingsItem = NSMenuItem(title: "Mapbox Settings…", action: nil, keyEquivalent: "")
    private var selectedStyle: RouteMapStyle = .apple
    var onSettings: (() -> Void)?
    var onStyle: ((RouteMapStyle) -> Void)?
    var onOpen: (() -> Void)?

    init(styles: [RouteMapStyle]) {
        super.init(frame: .zero, pullsDown: false)
        autoenablesItems = false
        for style in styles {
            addItem(withTitle: style.title)
            lastItem?.tag = style.rawValue
        }
        selectedStyle = styles[0]
        menu?.addItem(.separator())
        statusItem.tag = -1
        statusItem.isEnabled = false
        menu?.addItem(statusItem)
        settingsItem.tag = -2
        settingsItem.toolTip = MapboxSettingsLink.directions
        menu?.addItem(settingsItem)
        target = self
        action = #selector(changed)
        NotificationCenter.default.addObserver(self, selector: #selector(opening),
            name: NSPopUpButton.willPopUpNotification, object: self)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    // The status and settings rows can expand the open menu without widening the toolbar.
    override var intrinsicContentSize: NSSize {
        NSSize(width: 120, height: super.intrinsicContentSize.height)
    }

    func display(_ style: RouteMapStyle) {
        selectedStyle = style
        selectItem(withTag: style.rawValue)
    }

    func refresh(_ resources: MapLibreResources) {
        let status = resources.credentials.status
        statusItem.title = status.title
        let icon = status.check == .verified ? "checkmark.circle.fill" : status.check == nil && !status.inaccessible
            ? "circle" : "exclamationmark.triangle"
        let color: NSColor = status.check == .verified ? .systemGreen : .secondaryLabelColor
        let image = NSImage(systemSymbolName: icon, accessibilityDescription: status.title)?
            .withSymbolConfiguration(.init(paletteColors: [color]))
        statusItem.image = image
        for item in itemArray where !item.isSeparatorItem {
            guard let style = RouteMapStyle(rawValue: item.tag) else { continue }
            item.isEnabled = resources.supports(style)
            item.toolTip = style.requiresToken && !status.enabled ? "Open Mapbox Settings… to verify a public token." : nil
        }
    }

    @objc private func opening() { onOpen?() }
    @objc private func changed() {
        if selectedItem === settingsItem {
            display(selectedStyle)
            onSettings?()
        } else if let style = RouteMapStyle(rawValue: selectedTag()) {
            selectedStyle = style
            onStyle?(style)
        } else { display(selectedStyle) }
    }
}
