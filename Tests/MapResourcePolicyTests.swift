import Foundation
import Security
import XCTest

final class MapResourcePolicyTests: XCTestCase {
    func testParentRequirementsParseForAdHocAndCertificateSignedBuilds() throws {
        for team in [nil, "TEAM123456"] as [String?] {
            let text = try XCTUnwrap(MapResourceSigning.parentRequirement(identifier: "com.example.preview", team: team))
            var requirement: SecRequirement?
            XCTAssertEqual(SecRequirementCreateWithString(text as CFString, [], &requirement), errSecSuccess)
            XCTAssertTrue(text.contains("identifier \"com.example.preview\""))
            XCTAssertEqual(text.contains("anchor apple generic"), team != nil)
        }
        XCTAssertNil(MapResourceSigning.parentRequirement(identifier: "invalid\" or always", team: nil))
        XCTAssertNil(MapResourceSigning.parentRequirement(identifier: "com.example.preview", team: "invalid\""))
    }

    func testPeerRequirementMatchesTheBundledExecutable() throws {
        let bundle = Bundle(for: Self.self)
        let text = try XCTUnwrap(MapResourceSigning.requirement(for: bundle.bundleURL))
        var requirement: SecRequirement?
        XCTAssertEqual(SecRequirementCreateWithString(text as CFString, [], &requirement), errSecSuccess)
        var code: SecStaticCode?
        XCTAssertEqual(SecStaticCodeCreateWithPath(try XCTUnwrap(bundle.executableURL) as CFURL, [], &code), errSecSuccess)
        XCTAssertEqual(SecStaticCodeCheckValidity(try XCTUnwrap(code), [], requirement), errSecSuccess)
    }

    func testExistingProviderResourcesAreAllowed() {
        for address in [
            "https://api.mapbox.com/v4/mapbox.satellite.json?secure&access_token=pk.fixture",
            "https://a.tiles.mapbox.com/v4/mapbox.satellite/13/2412/3078.jpg90?access_token=pk.fixture",
            "https://b.tiles.mapbox.com/v4/mapbox.satellite/0/0/0.jpg90",
            "https://tiles.openfreemap.org/planet",
            "https://tiles.openfreemap.org/planet/20261001_001001_pt/13/2412/3078.pbf",
            "https://tiles.openfreemap.org/fonts/Noto%20Sans%20Regular/0-255.pbf",
            "https://tiles.mapterhorn.com/tilejson.json",
            "https://tiles.mapterhorn.com/13/2412/3078.webp"
        ] { XCTAssertTrue(MapResourcePolicy.allows(URL(string: address)!), address) }
    }

    func testUnrelatedDestinationsAndMapboxAPIsAreRejected() {
        for address in [
            "http://tiles.mapterhorn.com/tilejson.json",
            "https://tiles.mapterhorn.com:8080/tilejson.json",
            "https://user:password@tiles.mapterhorn.com/tilejson.json",
            "https://tiles.mapterhorn.com/tilejson.json#fragment",
            "https://tiles.mapterhorn.com.example.org/tilejson.json",
            "https://api.mapbox.com/tokens/v2/example",
            "https://api.mapbox.com/v4/other.tileset.json",
            "https://api.mapbox.com/v4/mapbox.satellite/../other.json",
            "https://api.mapbox.com/v4/mapbox.satellite/%2e%2e/other.json",
            "https://tiles.openfreemap.org/unrelated",
            "https://127.0.0.1/tilejson.json",
            "file:///private/tmp/tilejson.json"
        ] { XCTAssertFalse(MapResourcePolicy.allows(URL(string: address)!), address) }
    }
}
