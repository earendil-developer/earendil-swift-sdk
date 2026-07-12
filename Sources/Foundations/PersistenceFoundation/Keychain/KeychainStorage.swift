import Foundation
import Security

/// A ``KeyValueStorage`` backed by the Apple Keychain (Security framework),
/// using generic passwords (`kSecClassGenericPassword`) scoped by a
/// `service` identifier.
///
/// Use this to persist secrets — access tokens, refresh tokens, API keys —
/// that must survive app launches without ending up in plaintext on disk.
///
/// ```swift
/// let keychain = KeychainStorage(
///     service: "io.acme.app",
///     accessibility: .afterFirstUnlockThisDeviceOnly
/// )
///
/// try await keychain.setData(tokenData, forKey: "auth.access")
/// let stored = try await keychain.data(forKey: "auth.access")
/// ```
///
/// Scope: every key is stored under the configured `service` (and
/// `accessGroup`, if provided). ``removeAll()`` only removes items owned by
/// this scope — it never touches unrelated Keychain entries.
public struct KeychainStorage: KeyValueStorage {

    /// The `kSecAttrService` used to scope every entry written by this
    /// storage.
    public let service: String

    /// Optional `kSecAttrAccessGroup` for shared-keychain scenarios
    /// (app groups, extensions). `nil` means the app's private keychain.
    public let accessGroup: String?

    /// Accessibility class applied to every new entry.
    public let accessibility: KeychainAccessibility

    /// Create a Keychain-backed storage.
    ///
    /// - Parameters:
    ///   - service: The `kSecAttrService` value. Namespace it per app or
    ///     per module (e.g. reverse-DNS).
    ///   - accessGroup: An optional keychain access group identifier.
    ///   - accessibility: When the entries become readable. Defaults to
    ///     ``KeychainAccessibility/whenUnlockedThisDeviceOnly``.
    public init(
        service: String,
        accessGroup: String? = nil,
        accessibility: KeychainAccessibility = .whenUnlockedThisDeviceOnly
    ) {
        self.service = service
        self.accessGroup = accessGroup
        self.accessibility = accessibility
    }

    public func data(forKey key: String) async throws -> Data? {
        try validate(key)
        var query = baseQuery(for: key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        switch status {
        case errSecSuccess:
            return result as? Data
        case errSecItemNotFound:
            return nil
        default:
            throw PersistenceFoundationError.keychainFailure(status: status, operation: "copy")
        }
    }

    public func setData(_ data: Data?, forKey key: String) async throws {
        try validate(key)
        guard let data else {
            try await remove(forKey: key)
            return
        }

        let query = baseQuery(for: key)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: accessibility.rawValue
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        switch updateStatus {
        case errSecSuccess:
            return
        case errSecItemNotFound:
            var addQuery = query
            addQuery.merge(attributes) { _, new in new }
            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw PersistenceFoundationError.keychainFailure(status: addStatus, operation: "add")
            }
        default:
            throw PersistenceFoundationError.keychainFailure(status: updateStatus, operation: "update")
        }
    }

    public func remove(forKey key: String) async throws {
        try validate(key)
        let status = SecItemDelete(baseQuery(for: key) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw PersistenceFoundationError.keychainFailure(status: status, operation: "delete")
        }
    }

    public func removeAll() async throws {
        // `SecItemDelete` semantics differ across macOS (legacy file-based
        // keychain, deletes one match at a time) and iOS (data-protection
        // keychain, matches multiple). Iterating over ``allKeys()`` and
        // deleting one entry at a time is the portable behaviour.
        for key in try await allKeys() {
            try await remove(forKey: key)
        }
    }

    public func allKeys() async throws -> [String] {
        var query = scopeQuery()
        query[kSecMatchLimit as String] = kSecMatchLimitAll
        query[kSecReturnAttributes as String] = true

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        switch status {
        case errSecSuccess:
            guard let items = result as? [[String: Any]] else { return [] }
            return items.compactMap { $0[kSecAttrAccount as String] as? String }
        case errSecItemNotFound:
            return []
        default:
            throw PersistenceFoundationError.keychainFailure(status: status, operation: "copyAll")
        }
    }

    private func baseQuery(for key: String) -> [String: Any] {
        var query = scopeQuery()
        query[kSecAttrAccount as String] = key
        return query
    }

    private func scopeQuery() -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service
        ]
        if let accessGroup {
            query[kSecAttrAccessGroup as String] = accessGroup
        }
        return query
    }

    private func validate(_ key: String) throws {
        if key.isEmpty {
            throw PersistenceFoundationError.invalidKey(key)
        }
    }
}
