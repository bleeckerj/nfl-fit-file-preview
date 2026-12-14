import SwiftUI

enum FITPreviewLinks {
    static let account = URL(string: "https://account.mapbox.com/access-tokens/")!
    static let support = URL(string: "https://ko-fi.com/nearfuturelaboratory")!
    static let project = URL(string: "https://nearfuturelaboratory.com/projects/2026/10/fit-preview/")!
}

struct TipLink: View {
    var body: some View {
        Link("Leave a tip on Ko-fi ↗", destination: FITPreviewLinks.support)
            .fixedSize()
    }
}
