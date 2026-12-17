import SwiftUI

enum FileAccessSettings {
    static func open(using openURL: (URL) -> Bool) -> Bool {
        let pane = "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension"
        return [pane + "?Privacy_FilesAndFolders", pane].contains { address in
            guard let url = URL(string: address) else { return false }
            return openURL(url)
        }
    }

    @MainActor static func show() {
        if open(using: NSWorkspace.shared.open) {
            SettingsGuidePanel.fileAccess.showBesideSettings()
        } else {
            let alert = NSAlert()
            alert.messageText = "Couldn’t open System Settings"
            alert.informativeText = FileAccessHelp.directions
            alert.runModal()
        }
    }
}

struct FileAccessGuide: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Files & Folders", systemImage: "folder").font(.headline)
            Text("Under **Privacy & Security**, open **Files & Folders**. If **FIT Preview** is listed, allow just the folder or drive you were using.")
            Text("Return to the route and click **Try Again**.")
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
        .frame(width: 268, alignment: .leading)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
