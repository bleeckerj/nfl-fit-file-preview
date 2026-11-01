import Foundation
import Security
import OSLog

enum MapResourceSigning {
    // Pin the client connection to the actual bundled helper, including ad-hoc builds.
    static func requirement(for bundleURL: URL) -> String? {
        var code: SecStaticCode?
        guard let executable = Bundle(url: bundleURL)?.executableURL else {
            diagnostic("bundle", -1); return nil
        }
        let created = SecStaticCodeCreateWithPath(executable as CFURL, [], &code)
        guard created == errSecSuccess, let code else {
            Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "MapResources").error("Map peer code lookup failed: \(created, privacy: .public)")
            return nil
        }
        return requirement(for: code)
    }

    static func parentRequirement(service: Bundle) -> String? {
        guard let serviceID = service.bundleIdentifier, let separator = serviceID.lastIndex(of: ".") else { return nil }
        let parentID = String(serviceID[..<separator])
        var ownCode: SecCode?
        guard SecCodeCopySelf([], &ownCode) == errSecSuccess, let ownCode else { return nil }
        var code: SecStaticCode?
        guard SecCodeCopyStaticCode(ownCode, [], &code) == errSecSuccess, let code else { return nil }
        var information: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &information) == errSecSuccess else { return nil }
        let team = (information as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String
        return parentRequirement(identifier: parentID, team: team)
    }

    static func parentRequirement(identifier: String, team: String?) -> String? {
        guard identifier.range(of: "^[A-Za-z0-9.-]+$", options: .regularExpression) != nil else { return nil }
        var text = "identifier \"\(identifier)\""
        if let team {
            guard team.range(of: "^[A-Za-z0-9]+$", options: .regularExpression) != nil else { return nil }
            text += " and anchor apple generic and certificate leaf[subject.OU] = \"\(team)\""
        }
        var requirement: SecRequirement?
        guard SecRequirementCreateWithString(text as CFString, [], &requirement) == errSecSuccess else { return nil }
        return text
    }

    private static func requirement(for code: SecStaticCode) -> String? {
        var information: CFDictionary?
        let copied = SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &information)
        guard copied == errSecSuccess,
              let hash = (information as? [String: Any])?[kSecCodeInfoUnique as String] as? Data,
              !hash.isEmpty else {
            Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "MapResources").error("Map peer signature lookup failed: \(copied, privacy: .public)")
            return nil
        }
        return "cdhash H\"\(hash.map { String(format: "%02x", $0) }.joined())\""
    }

    private static func diagnostic(_ stage: String, _ code: OSStatus) {
        Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "MapResources").error("Map peer validation \(stage, privacy: .public): \(code, privacy: .public)")
    }
}
