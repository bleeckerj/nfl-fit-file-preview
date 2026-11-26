import SwiftUI
import AppKit

struct SetupView: View {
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
            Text("Select a FIT, GPX, TCX, or KML file in Finder and press Space. Move across the chart to locate a reading on the map. Select Terrain to rotate a 3D model of the ground around the route. Choose Show details for coordinates, stored names, and sensor summaries.")
                .fixedSize(horizontal: false, vertical: true)
            Text("Enable FIT Route Preview and FIT Route Thumbnails under System Settings → General → Login Items & Extensions → Quick Look. Keep this app in your Applications folder.")
                .fixedSize(horizontal: false, vertical: true)
            Text("Files are decoded on your Mac. Apple Maps is the default. Relief uses OpenFreeMap and Mapterhorn. Terrain loads Mapterhorn tiles when selected. Map services receive requests for the viewed area. Finder thumbnails work offline.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Open Extension Settings") {
                    guard let url = URL(string: "x-apple.systempreferences:com.apple.ExtensionsPreferences") else { return }
                    NSWorkspace.shared.open(url)
                }
                Spacer()
                Button("Done") { NSApplication.shared.terminate(nil) }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
        .frame(width: 480)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
