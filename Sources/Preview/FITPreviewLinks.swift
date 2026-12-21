import SwiftUI

enum FITPreviewLinks {
    static let mapboxSignup = URL(string: "https://account.mapbox.com/auth/signup/")!
    static let account = URL(string: "https://console.mapbox.com/account/access-tokens/")!
    static let tokenHelp = URL(string: "https://docs.mapbox.com/accounts/guides/tokens/")!
    static let support = URL(string: "https://ko-fi.com/nearfuturelaboratory")!
    static let project = URL(string: "https://nearfuturelaboratory.com/projects/2026/10/fit-preview/")!
}

struct TipLink: View {
    var body: some View {
        Link("Leave a tip on Ko-fi ↗", destination: FITPreviewLinks.support)
            .fixedSize()
    }
}
