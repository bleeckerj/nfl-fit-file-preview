import Foundation
import Security

protocol MapboxVault {
    func read() throws -> Data?
    func write(_ value: Data) throws
    func remove() throws
}

struct MapboxKeychain: MapboxVault {
    static let preferencesGroup = "9DCTLJ9BY7.com.nearfuturelaboratory.fitpreview.shared"
    private static let accessGroup = "9DCTLJ9BY7.com.nearfuturelaboratory.fitpreview.mapbox"
    private let account: String

    init(account: String = "mapbox-public-token") { self.account = account }

    private var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.nearfuturelaboratory.fitpreview.mapbox",
            kSecAttrAccessGroup as String: Self.accessGroup,
            kSecAttrAccount as String: account,
            kSecUseDataProtectionKeychain as String: true,
            kSecAttrSynchronizable as String: false
        ]
    }

    func read() throws -> Data? {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var value: CFTypeRef?
        let result = SecItemCopyMatching(request as CFDictionary, &value)
        if result == errSecItemNotFound { return nil }
        try check(result)
        guard let data = value as? Data else { throw Failure(status: errSecDecode) }
        return data
    }

    func write(_ value: Data) throws {
        let attributes: [String: Any] = [
            kSecValueData as String: value,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            try check(SecItemAdd(query.merging(attributes) { _, new in new } as CFDictionary, nil))
        } else { try check(status) }
    }

    func remove() throws {
        let status = SecItemDelete(query as CFDictionary)
        if status != errSecItemNotFound { try check(status) }
    }

    struct Failure: Error {
        let status: OSStatus
        var missingEntitlement: Bool { status == errSecMissingEntitlement }
    }

    private func check(_ status: OSStatus) throws {
        if status != errSecSuccess { throw Failure(status: status) }
    }
}
