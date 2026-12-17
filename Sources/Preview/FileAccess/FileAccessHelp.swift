import SwiftUI

struct FileAccessHelp: View {
    static let directions = "Open System Settings → Privacy & Security → Files & Folders. If FIT Preview is listed, allow access to the affected folder or drive."
    let issue: RouteFileAccess
    let retry: () -> Void
    let cancel: () -> Void
    var openSettings: (@escaping (Bool) -> Void) -> Void = { completion in
        #if FIT_APP
        FileAccessSettings.show()
        completion(true)
        #else
        MapResourceConnection.openFileAccessSettings(completion: completion)
        #endif
    }
    @State private var showDirections = false

    private var saving: Bool { issue.operation == .save }
    private var advice: String {
        if showDirections { return Self.directions }
        if saving {
            return "FIT Preview can’t write to this folder. Check its permissions or click Try Again to choose a different location."
        }
        if let location = issue.protectedLocation {
            let name = location.count > 30 ? "this drive" : location
            return "Allow FIT Preview to access \(name) if listed in Files & Folders. Otherwise, choose File → Open in FIT Preview and select the route again."
        }
        return "In Finder, select the file and choose File → Get Info. Check Sharing & Permissions, then try again."
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            card.fixedSize(horizontal: false, vertical: true)
            ScrollView { card }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(saving ? "Permission needed to save this PNG" : "Permission needed to open this route", systemImage: "lock")
                .font(.title2.bold())
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: issue.file.lastPathComponent).fontWeight(.semibold)
                    .lineLimit(1).truncationMode(.middle)
                Text(verbatim: issue.file.deletingLastPathComponent().path)
                    .font(.callout).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            .help(issue.file.path)
            Text(advice).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 68, alignment: .topLeading)
            if issue.protectedLocation != nil {
                Button("Open Files & Folders Settings…") {
                    openSettings { opened in showDirections = !opened }
                }
            }
            Divider()
            HStack {
                if saving { Button("Cancel", action: cancel) }
                Spacer()
                Button("Try Again", action: retry)
                    .buttonStyle(.borderedProminent)
                    .help(saving ? "Choose where to save the PNG again." : "Read this route again.")
            }
        }
        .frame(maxWidth: 420, alignment: .leading)
        .padding(20)
    }
}
