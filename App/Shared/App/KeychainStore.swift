import Foundation
import Security
import os

/// Stores small secrets (the Claude API key) in the system Keychain, never in UserDefaults or files.
///
/// Uses the modern data-protection keychain. On macOS that requires the app to be signed with a
/// developer team; development builds signed "to run locally" get `errSecMissingEntitlement`
/// (-34018), so there we fall back to the classic login keychain.
enum KeychainStore {
    private static let service = "com.davidlinpro.MyFeed"
    private static let log = Logger(subsystem: "com.davidlinpro.MyFeed", category: "keychain")

    enum Failure: Error, LocalizedError {
        case status(OSStatus)

        var errorDescription: String? {
            switch self {
            case .status(let s):
                let message = SecCopyErrorMessageString(s, nil) as String? ?? "unknown error"
                return "Couldn't save to the Keychain: \(message) (\(s))."
            }
        }
    }

    static func string(for account: String) -> String? {
        for modern in variants {
            var query = baseQuery(account, modern: modern)
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            var item: CFTypeRef?
            let status = SecItemCopyMatching(query as CFDictionary, &item)
            if status == errSecSuccess, let data = item as? Data, let value = String(data: data, encoding: .utf8) {
                if !modern { migrateToModern(value, account: account) }
                return value
            }
        }
        return nil
    }

    /// Saves `value`, or deletes the item when `value` is nil or empty.
    static func set(_ value: String?, for account: String) throws {
        for modern in variants { SecItemDelete(baseQuery(account, modern: modern) as CFDictionary) }
        guard let value, !value.isEmpty else { return }

        var lastStatus = errSecSuccess
        for modern in variants {
            var query = baseQuery(account, modern: modern)
            query[kSecValueData as String] = Data(value.utf8)
            query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            lastStatus = SecItemAdd(query as CFDictionary, nil)
            if lastStatus == errSecSuccess {
                log.info("Saved \(account, privacy: .public) (modern keychain: \(modern))")
                return
            }
            log.error("SecItemAdd failed: \(lastStatus) (modern keychain: \(modern))")
            // Only a missing-entitlement error is worth retrying in the classic keychain.
            guard lastStatus == errSecMissingEntitlement else { break }
        }
        throw Failure.status(lastStatus)
    }

    /// A value saved by an unsigned development build sits in the classic keychain. Once the app is
    /// signed with a team, move it to the modern keychain so macOS stops asking for access.
    private static func migrateToModern(_ value: String, account: String) {
        var query = baseQuery(account, modern: true)
        query[kSecValueData as String] = Data(value.utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        guard SecItemAdd(query as CFDictionary, nil) == errSecSuccess else { return }
        SecItemDelete(baseQuery(account, modern: false) as CFDictionary)
        log.info("Moved \(account, privacy: .public) to the modern keychain")
    }

    /// Modern keychain first; on macOS also the classic login keychain as a fallback.
    private static var variants: [Bool] {
        #if os(macOS)
        [true, false]
        #else
        [true]
        #endif
    }

    private static func baseQuery(_ account: String, modern: Bool) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        if modern { query[kSecUseDataProtectionKeychain as String] = true }
        return query
    }

    #if DEBUG
    /// Logs the result and stores it under the `KeychainSelfTestResult` default, for scripts to read.
    private static func report(_ result: String) {
        log.notice("SELFTEST \(result, privacy: .public)")
        print("SELFTEST \(result)"); fflush(stdout)
        UserDefaults.standard.set("\(Date.now.formatted(.iso8601)) \(result)", forKey: "KeychainSelfTestResult")
    }

    /// Launch with `-KeychainSelfTest YES` to check save → read → delete and log the result.
    static func runSelfTestIfRequested() {
        guard UserDefaults.standard.bool(forKey: "KeychainSelfTest") else { return }
        let account = "self-test"
        do {
            try set("self-test-value", for: account)
            let readBack = string(for: account)
            try set(nil, for: account)
            let afterDelete = string(for: account)
            report("save=ok read=\(readBack == "self-test-value") deleted=\(afterDelete == nil)")
        } catch {
            report("save=FAILED \(error.localizedDescription)")
        }
    }
    #endif
}
