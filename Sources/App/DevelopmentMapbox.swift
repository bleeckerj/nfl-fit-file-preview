#if DEBUG
import Foundation

enum DevelopmentMapbox {
    private struct Configuration: Decodable { let publicToken: String }

    // Exercise the signed app's real access group without using the user's account or preferences.
    @MainActor static func checkKeychain() -> Int32 {
        let vault = MapboxKeychain(account: "verification-" + UUID().uuidString)
        do {
            guard try vault.read() == nil else { return 1 }
            defer { try? vault.remove() }
            for _ in 0..<2 {
                let value = "pk." + UUID().uuidString
                try MapboxStore(vault: vault, preferences: nil).saveVerified(value, at: Date())
                guard MapboxStore(vault: vault, preferences: nil).activeToken == value else { return 1 }
            }
            try vault.remove()
            guard try vault.read() == nil else { return 1 }
            print("Shared Keychain save, reopen, replace and remove passed.")
            return 0
        } catch let failure as MapboxKeychain.Failure {
            print("Shared Keychain check failed with status \(failure.status).")
            return 1
        } catch { return 1 }
    }

    // Read the ignored local configuration from stdin only on explicit developer request.
    @MainActor static func importIfMissing() async -> Int32 {
        let store = MapboxStore.shared
        guard !store.status.inaccessible else {
            print("Shared Keychain is unavailable.")
            return 1
        }
        guard store.savedToken == nil else {
            print("Existing Mapbox credential preserved.")
            return 0
        }
        guard let configuration = try? JSONDecoder().decode(Configuration.self,
            from: FileHandle.standardInput.readDataToEndOfFile()),
              let token = MapboxRequest.publicToken(configuration.publicToken) else {
            print("Expected a local configuration with a public Mapbox token.")
            return 1
        }
        let result = await MapboxValidator.test(token)
        guard result == .verified else {
            print(result.message)
            return 1
        }
        store.refresh()
        guard !store.status.inaccessible, store.savedToken == nil else { return 1 }
        do {
            try store.saveVerified(token, at: Date())
            print("Verified a fixed satellite tile and saved the development token in Keychain.")
            return 0
        } catch {
            print("Could not save the development token in Keychain.")
            return 1
        }
    }
}
#endif
