import SwiftUI

struct MapboxSignupLink: View {
    var body: some View {
        Link("Sign up for free ↗", destination: FITPreviewLinks.mapboxSignup)
            .accessibilityLabel("Sign up for a free Mapbox account")
    }
}

struct MapboxTokenGuide: View {
    let replacing: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Get a free personal Mapbox key").font(.title2.bold())
            Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    Text("1.").bold()
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Create a Mapbox account or sign in to an existing one.")
                        HStack(spacing: 18) {
                            MapboxSignupLink()
                            Link("Access tokens ↗", destination: FITPreviewLinks.account)
                        }
                    }
                }
                GridRow {
                    Text("2.").bold()
                    Text("Mapbox calls your key a public access token. Copy the token starting with `pk.` Keep secret tokens starting with `sk.` private.")
                }
                GridRow {
                    Text("3.").bold()
                    Text("Click Done, paste the token in Settings, then click Test Connection. If the test succeeds, click \(replacing ? "Replace" : "Save").")
                }
            }
            Text("FIT Preview stores your token in your Mac’s Keychain. Free use has limits. If you add a payment method, Mapbox can charge for usage above the free tier.")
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
