import Foundation

/// Only classify failures from local file operations, never map downloads or parsing.
struct RouteFileAccess: LocalizedError {
    enum Operation { case read, save }
    let operation: Operation
    let file: URL

    init?(_ error: Error, at file: URL, operation: Operation) {
        guard file.isFileURL, Self.isDenied(error as NSError) else { return nil }
        self.operation = operation
        self.file = file
    }

    private static func isDenied(_ error: NSError) -> Bool {
        var cause: NSError? = error
        // Cocoa can wrap POSIX errors. Bound the walk even for a cyclic error chain.
        for _ in 0..<8 {
            guard let item = cause else { return false }
            switch item.domain {
            case NSCocoaErrorDomain:
                if [NSFileReadNoPermissionError, NSFileWriteNoPermissionError].contains(item.code) { return true }
            case NSPOSIXErrorDomain:
                return item.code == EACCES || item.code == EPERM
            default: return false
            }
            cause = item.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        return false
    }

    var errorDescription: String? {
        operation == .read ? "FIT Preview needs permission to read this route." :
            "FIT Preview needs permission to save the PNG here."
    }

    // A denial alone doesn't mean there is a switch for this file in System Settings.
    var protectedLocation: String? {
        let parts = file.deletingLastPathComponent().standardizedFileURL.pathComponents
        if parts.count >= 3, parts[1] == "Volumes" { return parts[2] }
        guard parts.count >= 4, parts[1] == "Users" else { return nil }
        switch parts[3] {
        case "Desktop", "Documents", "Downloads": return parts[3]
        case "Library" where parts.dropFirst(4).starts(with: ["Mobile Documents", "com~apple~CloudDocs"]):
            return "iCloud Drive"
        default: return nil
        }
    }
}

enum RouteFileReader {
    static func read(_ url: URL, limit: Int, tooLarge: Error, unreadable: Error,
                     options: Data.ReadingOptions = []) throws -> Data {
        try Task.checkCancellation()
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let size: Int
        do { size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0 }
        catch { throw RouteFileAccess(error, at: url, operation: .read) ?? unreadable }
        guard size <= limit else { throw tooLarge }
        do { return try Data(contentsOf: url, options: options) }
        catch { throw RouteFileAccess(error, at: url, operation: .read) ?? unreadable }
    }
}
