import Foundation

/// Errors thrown by the PersistenceFoundation package while reading, writing,
/// or transcoding stored values.
public enum PersistenceFoundationError: Error, LocalizedError, Sendable, Equatable {
    /// A Keychain call failed. Includes the raw `OSStatus` and a short label
    /// describing the operation that failed (`"add"`, `"update"`, `"delete"`,
    /// `"copy"`, `"copyAll"`).
    case keychainFailure(status: OSStatus, operation: String)
    /// Decoding the stored `Data` back into the requested type failed.
    case decodingFailed(key: String, reason: String)
    /// Encoding the caller-provided value to `Data` failed.
    case encodingFailed(key: String, reason: String)
    /// The key is empty or otherwise not usable by the underlying storage.
    case invalidKey(String)

    public var errorDescription: String? {
        switch self {
        case .keychainFailure(let status, let operation):
            return "Keychain \(operation) failed with OSStatus \(status)."
        case .decodingFailed(let key, let reason):
            return "Failed to decode value at key '\(key)': \(reason)"
        case .encodingFailed(let key, let reason):
            return "Failed to encode value for key '\(key)': \(reason)"
        case .invalidKey(let key):
            return "Invalid storage key '\(key)'."
        }
    }
}
