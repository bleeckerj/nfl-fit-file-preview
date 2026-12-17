import SwiftUI
import XCTest

final class RouteFileAccessTests: XCTestCase {
    private let downloads = URL(fileURLWithPath: "/Users/test/Downloads/Routes/ride.fit")

    func testOnlyFilePermissionErrorsOfferHelp() throws {
        let wrapped = NSError(domain: NSCocoaErrorDomain, code: NSFileReadUnknownError,
                              userInfo: [NSUnderlyingErrorKey: POSIXError(.EPERM)])
        for error: Error in [wrapped, POSIXError(.EACCES), CocoaError(.fileReadNoPermission),
                             CocoaError(.fileWriteNoPermission)] {
            let issue = try XCTUnwrap(RouteFileAccess(error, at: downloads, operation: .read))
            XCTAssertEqual(issue.file, downloads)
            XCTAssertEqual(issue.protectedLocation, "Downloads")
        }
        for error: Error in [POSIXError(.ENOENT), POSIXError(.EROFS), CocoaError(.fileWriteOutOfSpace),
                             CocoaError(.fileReadCorruptFile), URLError(.noPermissionsToReadFile),
                             FITPreviewError.malformed, CancellationError()] {
            XCTAssertNil(RouteFileAccess(error, at: downloads, operation: .read))
        }
        XCTAssertNil(RouteFileAccess(POSIXError(.EPERM), at: URL(string: "https://example.com/")!, operation: .read))
    }

    func testProtectedLocationsAndOrdinaryFilePermissions() {
        let paths: [(String, String?)] = [
            ("/Users/test/Desktop/sub/ride.fit", "Desktop"),
            ("/Users/test/Documents/ride.gpx", "Documents"),
            ("/Users/test/Library/Mobile Documents/com~apple~CloudDocs/ride.kml", "iCloud Drive"),
            ("/Volumes/OMATA/Activities/ride.fit", "OMATA"),
            ("/Volumes/Network Share/ride.gpx", "Network Share"),
            ("/tmp/Downloads/ride.fit", nil), ("/Users/test/DocumentsOld/ride.fit", nil)
        ]
        for (path, expected) in paths {
            let issue = RouteFileAccess(POSIXError(.EACCES), at: URL(fileURLWithPath: path), operation: .read)
            XCTAssertEqual(issue?.protectedLocation, expected, path)
        }
    }

    @MainActor func testDeniedReadsAndPNGWriteThenRestoredAccess() throws {
        let manager = FileManager.default
        let folder = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: folder, withIntermediateDirectories: false)
        defer {
            try? manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
            try? manager.removeItem(at: folder)
        }
        let document = Data("<gpx version=\"1.1\"><trk><trkseg><trkpt lat=\"1\" lon=\"2\"/><trkpt lat=\"2\" lon=\"3\"/></trkseg></trk></gpx>".utf8)
        let files = ["fit", "gpx", "tcx", "kml"].map { folder.appendingPathComponent("ride." + $0) }
        for url in files {
            try document.write(to: url)
            try manager.setAttributes([.posixPermissions: 0], ofItemAtPath: url.path)
            XCTAssertThrowsError(try RouteFileDecoder.decode(url: url)) { error in
                XCTAssertEqual((error as? RouteFileAccess)?.file, url, "\(error)")
                XCTAssertEqual((error as? RouteFileAccess)?.operation, .read)
            }
            try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        }
        XCTAssertEqual(try RouteFileDecoder.decode(url: files[1]).filename, "ride.gpx")
        let dest = folder.appendingPathComponent("ride.png")
        try manager.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)
        XCTAssertThrowsError(try RouteFrameStage.write(Data([1]), to: dest, source: files[1])) { error in
            XCTAssertEqual((error as? RouteFileAccess)?.operation, .save)
            XCTAssertEqual((error as? RouteFileAccess)?.file, dest)
        }
        try manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        try RouteFrameStage.write(Data([1]), to: dest, source: files[1])
        XCTAssertEqual(try Data(contentsOf: files[1]), document)
        XCTAssertEqual(try Data(contentsOf: dest), Data([1]))
        for url in files {
            try manager.removeItem(at: url)
            XCTAssertThrowsError(try RouteFileDecoder.decode(url: url)) { XCTAssertFalse($0 is RouteFileAccess) }
        }
    }

    func testSettingsLinkAndFallbackAreFixed() {
        var requests: [String] = []
        XCTAssertTrue(FileAccessSettings.open { requests.append($0.absoluteString); return true })
        XCTAssertEqual(requests, ["x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_FilesAndFolders"])
        requests.removeAll()
        XCTAssertFalse(FileAccessSettings.open { requests.append($0.absoluteString); return false })
        XCTAssertEqual(requests.count, 2)
        XCTAssertEqual(requests.last, "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension")
        XCTAssertEqual(MapResourceConnection.fileAccessLink.absoluteString, "fitpreview://settings/files-and-folders")
    }
}
