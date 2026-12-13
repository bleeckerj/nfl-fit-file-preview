import AppKit

enum TerrainBackground: String, CaseIterable {
    case void, clouds, stars

    static let preferenceKey = "terrainBackground"

    static func saved(in defaults: UserDefaults) -> Self {
        defaults.string(forKey: preferenceKey).flatMap(Self.init(rawValue:)) ?? .clouds
    }
}

final class TerrainBackgroundPicker: NSPopUpButton {
    private let defaults: UserDefaults
    var onChange: ((TerrainBackground) -> Void)?
    private(set) var background: TerrainBackground

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        background = .saved(in: defaults)
        super.init(frame: .zero, pullsDown: false)
        for choice in TerrainBackground.allCases {
            addItem(withTitle: choice.rawValue.capitalized)
            lastItem?.representedObject = choice.rawValue
        }
        selectItem(withTitle: background.rawValue.capitalized)
        setAccessibilityLabel("Terrain background")
        toolTip = "Terrain background"
        target = self
        action = #selector(changeBackground)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc private func changeBackground() {
        guard let name = selectedItem?.representedObject as? String,
              let choice = TerrainBackground(rawValue: name) else { return }
        background = choice
        defaults.set(choice.rawValue, forKey: TerrainBackground.preferenceKey)
        onChange?(choice)
    }
}
