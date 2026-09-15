import Foundation
import Security

/// The API key is a credential, so it lives in the Keychain rather than
/// UserDefaults. Nothing else in the app reads it.
///
/// Items are marked synchronizable, which puts them in iCloud Keychain: paste
/// the key once on the Mac, where you just created it and it is already on the
/// clipboard, and the phone picks it up. Nobody should be typing a hundred
/// characters of `sk-ant-...` on a phone keyboard.
public enum Keychain {
    private static let service = "com.example.Rung"

    public static func set(_ value: String, for key: String) {
        // Clear the synced copy AND any older device-only one, or the stale
        // local item wins every lookup and the new key is never seen.
        var wipe = base(key)
        wipe[kSecAttrSynchronizable as String] = kSecAttrSynchronizableAny
        SecItemDelete(wipe as CFDictionary)

        guard !value.isEmpty, let data = value.data(using: .utf8) else { return }
        var add = base(key)
        add[kSecValueData as String] = data
        add[kSecAttrSynchronizable as String] = true
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }

    public static func get(_ key: String) -> String? {
        var q = base(key)
        // `Any` so a key saved before syncing existed still resolves.
        q[kSecAttrSynchronizable as String] = kSecAttrSynchronizableAny
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// True when a key is stored, without pulling the secret into memory.
    public static var hasAPIKey: Bool {
        var q = base(apiKeyAccount)
        q[kSecAttrSynchronizable as String] = kSecAttrSynchronizableAny
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        return SecItemCopyMatching(q as CFDictionary, nil) == errSecSuccess
    }

    private static func base(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: key]
    }

    public static let apiKeyAccount = "anthropic.apiKey"
}
