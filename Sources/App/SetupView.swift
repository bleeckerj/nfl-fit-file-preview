import SwiftUI
import AppKit

struct SetupView: View {
    let openRoute: () -> Void
    let openSettings: () -> Void
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                Image(systemName: "map")
                    .font(.system(size: 34))
                    .foregroundStyle(.blue)
                VStack(alignment: .leading, spacing: 4) {
                    Text("FIT Preview").font(.title.bold())
                    Text("Recorded routes in Finder Quick Look")
                        .foregroundStyle(.secondary)
                }
            }
            Text("Open a FIT, GPX, TCX, or KML file to frame a map or terrain model and save a PNG. In Finder, press Space to inspect the route, then choose Frame & Save.")
                .fixedSize(horizontal: false, vertical: true)
            Text("Enable FIT Route Preview and FIT Route Thumbnails under System Settings → General → Login Items & Extensions → Quick Look. Keep this app in your Applications folder.")
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Quick Look Extensions…") {
                    guard let url = URL(string: "x-apple.systempreferences:com.apple.ExtensionsPreferences") else { return }
                    NSWorkspace.shared.open(url)
                }
                Spacer()
                TipLink()
            }
            Text("Files are decoded on your Mac. Apple Maps is the default. Relief and Terrain use open map providers. Optional satellite imagery uses Mapbox. Map services receive requests for the viewed area. Finder thumbnails work offline.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Settings…", action: openSettings)
                Spacer()
                Button("Done") { dismiss() }
                Button("Open Route…", action: openRoute)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
        .frame(width: 480)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
