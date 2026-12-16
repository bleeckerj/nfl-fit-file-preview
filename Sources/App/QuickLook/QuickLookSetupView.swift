import SwiftUI

struct QuickLookSetupView: View {
    var showSettings: () -> Void = { QuickLookSettings.show() }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Turn on both extensions in System Settings").font(.headline)
            QuickLookTargets()
            Button("Open Quick Look Settings…", action: showSettings)
                .buttonStyle(.borderedProminent)
                .help("Open System Settings and show the two Finder extensions to turn on.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
    }
}

struct QuickLookTargets: View {
    var compact = false

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
            extensionRow("eye", "FIT Route Preview", "Press Space to see the map.")
            extensionRow("square.grid.2x2", "FIT Route Thumbnails", "See routes on file icons.")
        }
    }

    private func extensionRow(_ symbol: String, _ name: String, _ purpose: String) -> some View {
        GridRow {
            Image(systemName: symbol).foregroundStyle(Color.accentColor)
                .frame(width: 18).accessibilityHidden(true)
            Text(name).fontWeight(.semibold)
            if !compact {
                Text(purpose).font(.callout).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
