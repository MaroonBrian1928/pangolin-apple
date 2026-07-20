import Foundation
import Security

/// Persists the tunnel connection snapshot (which contains the olm secret and session token)
/// in the keychain, shared between the app and the packet tunnel extension through the
/// app group access group. Credentials must never be stored in the VPN profile's
/// `providerConfiguration`, which the system persists as plain preference data.
///
/// The extension re-stores the snapshot itself on every app-initiated start, so an
/// OS-initiated (on-demand) start always reads an item written from the extension's own
/// keychain context - cross-context sharing is a convenience for the app's arming checks,
/// not a correctness requirement.
enum TunnelSnapshotKeychain {
    private static let accessGroup = "group.net.pangolin.Pangolin"
    private static let service = "net.pangolin.Pangolin.TunnelSnapshot"
    private static let snapshotAccount = "connectionSnapshot"
    private static let failureCountAccount = "onDemandStartFailures"

    private static func baseQuery(account: String) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessGroup as String: accessGroup,
        ]
        #if os(macOS)
            // App-group keychain sharing on macOS only works through the data protection
            // keychain (the file-based keychain is tied to the login session, which the
            // system extension runs outside of).
            query[kSecUseDataProtectionKeychain as String] = true
        #endif
        return query
    }

    private static func write(_ data: Data, account: String) -> Bool {
        SecItemDelete(baseQuery(account: account) as CFDictionary)

        var attributes = baseQuery(account: account)
        attributes[kSecValueData as String] = data
        // After-first-unlock so an OS-initiated on-demand start can read it while the
        // device is locked; this-device-only keeps it out of backups and off iCloud.
        attributes[kSecAttrAccessible as String] =
            kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess
    }

    private static func read(account: String) -> Data? {
        var query = baseQuery(account: account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else {
            return nil
        }
        return result as? Data
    }

    // MARK: - Connection snapshot

    /// Stores the snapshot, replacing any previous one. Returns false when the value
    /// cannot be serialized or the write fails; callers must then leave on-demand disarmed.
    @discardableResult
    static func store(_ snapshot: [String: NSObject]) -> Bool {
        guard JSONSerialization.isValidJSONObject(snapshot),
            let data = try? JSONSerialization.data(withJSONObject: snapshot)
        else {
            return false
        }
        return write(data, account: snapshotAccount)
    }

    static func load() -> [String: NSObject]? {
        guard let data = read(account: snapshotAccount),
            let object = try? JSONSerialization.jsonObject(with: data),
            let dictionary = object as? [String: Any]
        else {
            return nil
        }
        return dictionary.compactMapValues { $0 as? NSObject }
    }

    static func delete() {
        SecItemDelete(baseQuery(account: snapshotAccount) as CFDictionary)
        SecItemDelete(baseQuery(account: failureCountAccount) as CFDictionary)
    }

    // MARK: - On-demand failure latch

    /// Consecutive OS-initiated starts that failed. Once this reaches
    /// `onDemandFailureLimit` the extension stops booting from the snapshot (the stored
    /// credentials are presumed bad) and the app disarms on-demand the next time it runs,
    /// so a stale snapshot can't put the tunnel into a connect/fail loop.
    static let onDemandFailureLimit = 3

    static func consecutiveOnDemandFailures() -> Int {
        guard let data = read(account: failureCountAccount),
            let string = String(data: data, encoding: .utf8)
        else {
            return 0
        }
        return Int(string) ?? 0
    }

    static func recordOnDemandFailure() {
        let count = consecutiveOnDemandFailures() + 1
        _ = write(Data("\(count)".utf8), account: failureCountAccount)
    }

    static func clearOnDemandFailures() {
        SecItemDelete(baseQuery(account: failureCountAccount) as CFDictionary)
    }
}
