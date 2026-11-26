import Foundation
import UniformTypeIdentifiers
import XCTest

final class QuickLookTypeTests: XCTestCase {
    func testBuiltExtensionsDeclareSupportedFileTypes() throws {
        let products = Bundle(for: Self.self).bundleURL.deletingLastPathComponent()
        let app = products.appendingPathComponent("FIT Preview.app")
        let types: [String: Set<String>] = [
            "fit": ["com.garmin.fit", "com.omata.utility-app.fit"], "gpx": ["com.topografix.gpx"],
            "tcx": ["com.garmin.tcx"], "kml": ["com.google.earth.kml"],
        ]
        let appPlist = try read(app.appendingPathComponent("Contents/Info.plist"))
        let declarations = try XCTUnwrap(appPlist["UTImportedTypeDeclarations"] as? [[String: Any]])
        for extensionName in ["FITQuickLook", "FITThumbnails"] {
            let path = app.appendingPathComponent("Contents/PlugIns/\(extensionName).appex/Contents/Info.plist")
            let configuration = try XCTUnwrap(try read(path)["NSExtension"] as? [String: Any])
            let attributes = try XCTUnwrap(configuration["NSExtensionAttributes"] as? [String: Any])
            let identifiers = Set(try XCTUnwrap(attributes["QLSupportedContentTypes"] as? [String]))
            for (suffix, expectedIDs) in types {
                XCTAssertTrue(expectedIDs.isSubset(of: identifiers))
                for id in expectedIDs {
                    let declaration = try XCTUnwrap(declarations.first { $0["UTTypeIdentifier"] as? String == id })
                    let tags = try XCTUnwrap(declaration["UTTypeTagSpecification"] as? [String: Any])
                    XCTAssertEqual(Set(try XCTUnwrap(tags["public.filename-extension"] as? [String])),
                                   [suffix, suffix.uppercased()])
                }
                for spelling in [suffix, suffix.uppercased()] {
                    let actual = try XCTUnwrap(UTType(filenameExtension: spelling))
                    if !actual.isDynamic {
                        XCTAssertTrue(identifiers.compactMap { UTType($0) }.contains { actual.conforms(to: $0) },
                                      "The system prefers \(actual.identifier) for .\(spelling).")
                    }
                }
            }
        }
    }

    private func read(_ url: URL) throws -> [String: Any] {
        try XCTUnwrap(try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any])
    }
}
