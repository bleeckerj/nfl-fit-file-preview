import SwiftUI

struct SetupView: View {
    let openRoute: () -> Void
    let openSettings: () -> Void
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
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
            QuickLookSetupView()
            Text("Select a FIT, GPX, TCX, or KML file in Finder and press Space. Choose **Frame & Save** to save a map or terrain model as a PNG.")
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Text("Keep FIT Preview in Applications.").font(.callout)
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
