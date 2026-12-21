import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: MapboxSettingsModel
    @State private var confirmRemoval = false
    @State private var showingTokenGuide = false
    private var status: MapboxStatus { model.store.status }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Mapbox").font(.title2.bold())
                Text("Get a free personal Mapbox key for Blackbird and Satellite. Usage limits apply. Apple Maps, Relief and basic Terrain work without a key.")
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 18) {
                    MapboxSignupLink()
                    Link("Access tokens ↗", destination: FITPreviewLinks.account)
                    Button("How do I get a token?") { showingTokenGuide = true }
                        .buttonStyle(.link)
                }
                .sheet(isPresented: $showingTokenGuide) {
                    MapboxTokenGuide(replacing: status.lastVerified != nil)
                }
                HStack(spacing: 6) {
                    Image(systemName: status.check == .verified ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(status.check == .verified ? Color.green : Color.secondary)
                    Text(status.title).fontWeight(.medium)
                    Spacer()
                    if let date = status.lastVerified {
                        Text("Last verified \(date.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 4)
                SecureField(status.lastVerified == nil ? "Public token (pk.…)" : "Replacement public token (pk.…)",
                            text: $model.input)
                    .accessibilityLabel("Mapbox public token")
                    .textFieldStyle(.roundedBorder)
                    .disabled(model.missingPermission)
                    .onSubmit { test() }
                HStack(spacing: 10) {
                    Button("Test Connection", action: test).disabled(!model.canTest)
                    Button(status.lastVerified == nil ? "Save" : "Replace", action: model.save)
                        .disabled(!model.canSave)
                    Spacer()
                    Button("Remove", role: .destructive) { confirmRemoval = true }
                        .disabled(status.lastVerified == nil || model.testing)
                        .confirmationDialog("Remove the Mapbox token from this Mac?", isPresented: $confirmRemoval) {
                            Button("Remove", role: .destructive, action: model.remove)
                        }
                }
                Text(model.feedback)
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .topLeading)
            }
            Divider()
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Finder").font(.title2.bold())
                    Text("Route previews and thumbnails")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Quick Look Settings…", action: QuickLookSettings.show)
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                Text("Support FIT Preview").font(.title2.bold())
                Text("FIT Preview opens route files in Finder and saves maps as PNGs.")
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 18) {
                    TipLink()
                    Link("FIT Preview project ↗", destination: FITPreviewLinks.project)
                }
                let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
                let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
                Text("FIT Preview \(version) (\(build))").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(24)
        .frame(minWidth: 460, idealWidth: 530, maxWidth: 640, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear { model.store.refresh() }
    }

    private func test() { Task { await model.test() } }
}
