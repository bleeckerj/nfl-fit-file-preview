import Foundation
import Combine

@MainActor
final class MapboxSettingsModel: ObservableObject {
    let store: MapboxStore
    private let validate: (String) async -> MapboxCheck
    private var verified: (value: String, date: Date)?
    private var generation = 0
    private var lastID: UUID?
    private static let permissionMessage = "This copy lacks Keychain permission. Open the signed FIT Preview in Applications and choose Settings."
    private var observer: AnyCancellable?
    @Published var input = "" {
        didSet {
            generation += 1
            verified = nil
            testing = false
            message = ""
        }
    }
    @Published private(set) var testing = false
    @Published private(set) var message = ""

    init(store: MapboxStore, validate: @escaping (String) async -> MapboxCheck = MapboxValidator.test) {
        self.store = store
        self.validate = validate
        lastID = store.credentialID
        observer = store.$status.sink { [weak self] _ in
            guard let self else { return }
            if self.lastID != store.credentialID {
                self.lastID = store.credentialID
                self.input = ""
            }
            self.objectWillChange.send()
        }
    }

    var candidate: String? { MapboxRequest.publicToken(input) }
    var missingPermission: Bool { store.status.accessFailure == .missingEntitlement }
    var canTest: Bool { !missingPermission && !testing && (candidate != nil || (input.isEmpty && store.savedToken != nil)) }
    var canSave: Bool { !missingPermission && !testing && verified != nil && verified?.value == candidate }
    var feedback: String {
        if missingPermission { return Self.permissionMessage }
        if !input.isEmpty && candidate == nil { return "Use a public token starting with pk. Secret tokens are not accepted." }
        if testing { return "Checking satellite imagery…" }
        if !message.isEmpty { return message }
        if store.status.inaccessible { return "Shared Keychain access is unavailable. Check that you installed the signed app and unlocked your Mac." }
        if !input.isEmpty { return "Test the new token to enable saving." }
        if let check = store.status.check, check != .verified { return check.message }
        return ""
    }

    func test() async {
        guard canTest, let token = candidate ?? store.savedToken else { return }
        let currentID = store.savedToken == token ? store.credentialID : nil
        verified = nil
        testing = true
        let request = generation
        let result = await validate(token)
        guard generation == request else { return }
        testing = false
        guard !Task.isCancelled else { return }
        let date = Date()
        if let currentID { store.report(result, for: currentID, at: date) }
        guard request == generation else { return }
        if result == .verified, candidate != nil {
            verified = (token, date)
            message = store.savedToken == nil ? "Satellite imagery verified. Choose Save to use this token."
                : "Satellite imagery verified. Choose Replace to use this token."
        } else { message = result.message }
    }

    func save() {
        guard canSave, let verified else { return }
        do {
            try store.saveVerified(verified.value, at: verified.date)
            input = ""
            message = "Token saved in Keychain."
        } catch let failure as MapboxKeychain.Failure where failure.missingEntitlement {
            message = Self.permissionMessage
        } catch { message = "Couldn’t update Keychain. Your previous settings are unchanged." }
    }

    func remove() {
        do {
            try store.remove()
            input = ""
            message = "Token removed from this Mac."
        } catch let failure as MapboxKeychain.Failure where failure.missingEntitlement {
            message = Self.permissionMessage
        } catch { message = "Couldn’t remove the token from Keychain. Try again." }
    }
}
