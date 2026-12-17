import SwiftUI

struct QuickLookGuide: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Turn on both, then click Done.").font(.headline)
            QuickLookTargets(compact: true)
            Divider()
            Text("If you see a list, click \(Image(systemName: "info.circle")) beside **Quick Look** or **FIT Preview**.")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("If you see a list, click the info button beside Quick Look or FIT Preview.")
        }
        .padding(16)
        .frame(width: 256, alignment: .leading)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
