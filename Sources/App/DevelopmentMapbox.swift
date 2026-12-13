#if DEBUG
import Foundation

enum DevelopmentMapbox {
    private struct Configuration: Decodable { let publicToken: String }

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
