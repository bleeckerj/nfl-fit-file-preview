import SwiftUI

struct MapboxTokenGuide: View {
    let replacing: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Get a Mapbox token").font(.title2.bold())
            Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    Text("1.").bold()
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Sign in to Mapbox or create an account.")
                        Link("Open Mapbox Access Tokens ↗", destination: FITPreviewLinks.account)
                    }
                }
                GridRow {
                    Text("2.").bold()
                    Text("Copy your default public token. It starts with `pk.` Keep any secret token starting with `sk.` private.")
                }
                GridRow {
                    Text("3.").bold()
                    Text("Click Done, paste the token in Settings, then click Test Connection. If the test succeeds, click \(replacing ? "Replace" : "Save").")
                }
            }
            Text("FIT Preview stores the token in your Mac’s Keychain. Blackbird and Satellite imagery counts toward your Mapbox usage.")
                .foregroundStyle(.secondary)
            HStack {
                Link("Mapbox token guide ↗", destination: FITPreviewLinks.tokenHelp)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(24)
        .frame(width: 408, alignment: .leading)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
