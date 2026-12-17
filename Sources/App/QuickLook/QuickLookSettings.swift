import AppKit

enum QuickLookSettings {
    // A successful open means macOS accepted the URL. It says nothing about switch state.
    static func open(using openURL: (URL) -> Bool) -> Bool {
        let destinations = [
            "com.apple.ExtensionsPreferences?extensionPointIdentifier=com.apple.quicklook.preview",
            "com.apple.LoginItems-Settings.extension?ExtensionItems",
            "com.apple.LoginItems-Settings.extension"
        ]
        for destination in destinations {
            if let url = URL(string: "x-apple.systempreferences:" + destination), openURL(url) {
                return true
            }
        }
        return false
    }

    @MainActor static func show() {
        if open(using: NSWorkspace.shared.open) {
            SettingsGuidePanel.quickLook.showBesideSettings()
            return
        }
        let alert = NSAlert()
        alert.messageText = "Couldn’t open System Settings"
        alert.informativeText = "In System Settings, go to General → Login Items & Extensions. Click the info button next to Quick Look. Turn on FIT Route Preview and FIT Route Thumbnails."
        alert.runModal()
    }
}
