import Foundation
import Combine

struct MapboxStatus: Equatable {
    var lastVerified: Date?
    var check: MapboxCheck?
    enum AccessFailure { case missingEntitlement, unavailable }
    var accessFailure: AccessFailure?
    var inaccessible: Bool { accessFailure != nil }
    var enabled: Bool { lastVerified != nil && check?.denied != true && !inaccessible }

    var title: String {
        if inaccessible { return "Mapbox Keychain unavailable" }
        guard let check else { return "Mapbox token required" }
        switch check {
        case .verified: return "Mapbox verified"
        case .invalid: return "Mapbox token rejected"
        case .forbidden: return "Mapbox access denied"
        case .offline: return "Mapbox offline"
        case .rateLimited: return "Mapbox rate limited"
        case .unavailable: return "Mapbox unavailable"
        }
    }
}

@MainActor
final class MapboxStore: NSObject, ObservableObject {
    static let shared = MapboxStore(vault: MapboxKeychain(),
        preferences: UserDefaults(suiteName: MapboxKeychain.preferencesGroup), notify: true)
    private static let notification = Notification.Name("com.nearfuturelaboratory.fitpreview.mapbox.changed")
    private static let preference = "mapboxVerification"
    private struct Entry: Codable, Equatable {
        let id: UUID
        let token: String
        let verified: Date
    }
    private struct Verification: Codable {
        let id: UUID
        let check: MapboxCheck
        let verified: Date
    }

    private let vault: MapboxVault
    private let preferences: UserDefaults?
    private let notify: Bool
    private var entry: Entry?
    @Published private(set) var status = MapboxStatus()
    var savedToken: String? { entry?.token }
    var activeToken: String? { status.enabled ? savedToken : nil }
    var credentialID: UUID? { entry?.id }

    init(vault: MapboxVault, preferences: UserDefaults?, notify: Bool = false) {
        self.vault = vault
        self.preferences = preferences
        self.notify = notify
        super.init()
        if notify {
            DistributedNotificationCenter.default().addObserver(self, selector: #selector(changed(_:)),
                name: Self.notification, object: nil, suspensionBehavior: .deliverImmediately)
        }
        refresh()
    }

    @objc private func changed(_ note: Notification) {
        // Cross-process messages are hints only. Never accept credentials or status from a notification.
        refresh()
    }

    func refresh() {
        do {
            let data = try vault.read()
            let current = try data.map { try JSONDecoder().decode(Entry.self, from: $0) }
            let previous = entry
            entry = current
            var next = MapboxStatus()
            if let current {
                let saved = preferences?.data(forKey: Self.preference).flatMap {
                    try? JSONDecoder().decode(Verification.self, from: $0)
                }
                let match = saved?.id == current.id ? saved : nil
                next.lastVerified = match?.verified ?? current.verified
                next.check = match?.check ?? .verified
            }
            if next != status || current != previous { status = next }
        } catch {
            entry = nil
            let missing = (error as? MapboxKeychain.Failure)?.missingEntitlement == true
            let next = MapboxStatus(accessFailure: missing ? .missingEntitlement : .unavailable)
            if status != next { status = next }
        }
    }

    enum StoreError: Error { case invalid }

    func saveVerified(_ token: String, at date: Date) throws {
        guard let value = MapboxRequest.publicToken(token) else { throw StoreError.invalid }
        let next = Entry(id: UUID(), token: value, verified: date)
        try vault.write(JSONEncoder().encode(next))
        entry = next
        publish(.verified, date: date)
    }

    func remove() throws {
        try vault.remove()
        entry = nil
        preferences?.removeObject(forKey: Self.preference)
        status = MapboxStatus()
        broadcast()
    }

    func report(_ result: MapboxCheck, for id: UUID, at date: Date = Date()) {
        refresh()
        guard let entry, entry.id == id else { return }
        // A network interruption cannot reverse a previous authentication failure.
        if status.check?.denied == true && !result.denied && result != .verified { return }
        if status.check == result && result != .verified { return }
        publish(result, date: result == .verified ? date : status.lastVerified ?? entry.verified)
    }

    private func publish(_ result: MapboxCheck, date: Date) {
        guard let entry else { return }
        let value = Verification(id: entry.id, check: result, verified: date)
        preferences?.set(try? JSONEncoder().encode(value), forKey: Self.preference)
        status = MapboxStatus(lastVerified: date, check: result)
        broadcast()
    }

    private func broadcast() {
        guard notify else { return }
        DistributedNotificationCenter.default().postNotificationName(Self.notification, object: nil,
                                                                       userInfo: nil, deliverImmediately: true)
    }
}
