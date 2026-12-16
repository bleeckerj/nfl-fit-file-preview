import XCTest

final class QuickLookSettingsTests: XCTestCase {
    func testTargetsQuickLookWithoutOpeningAnotherPane() {
        var requests: [String] = []
        XCTAssertTrue(QuickLookSettings.open { url in
            requests.append(url.absoluteString)
            return true
        })
        XCTAssertEqual(requests, [
            "x-apple.systempreferences:com.apple.ExtensionsPreferences?extensionPointIdentifier=com.apple.quicklook.preview"
        ])
    }

    func testRejectedLinkFallsBackToExtensions() {
        var requests: [String] = []
        XCTAssertTrue(QuickLookSettings.open { url in
            requests.append(url.absoluteString)
            return requests.count == 2
        })
        XCTAssertEqual(requests.count, 2)
        XCTAssertEqual(requests.last, "x-apple.systempreferences:com.apple.LoginItems-Settings.extension?ExtensionItems")
    }

    func testFailureAfterTryingLoginItemsPane() {
        var requests: [URL] = []
        XCTAssertFalse(QuickLookSettings.open { url in
            requests.append(url)
            return false
        })
        XCTAssertEqual(requests.count, 3)
        XCTAssertEqual(requests.last?.absoluteString, "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")
        XCTAssertTrue(requests.allSatisfy { $0.scheme == "x-apple.systempreferences" })
    }
}
