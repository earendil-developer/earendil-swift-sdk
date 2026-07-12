import Foundation
import Security

/// A strongly-typed wrapper around Keychain accessibility constants
/// (`kSecAttrAccessible*`).
///
/// Choose the most restrictive option compatible with your use case:
/// - ``whenUnlockedThisDeviceOnly`` — the default and safest choice for
///   secrets that should never leave the device.
/// - ``afterFirstUnlockThisDeviceOnly`` — required if a background task
///   needs to read the value before the user has unlocked the device
///   post-reboot (e.g., silent push handlers).
/// - The non-`ThisDeviceOnly` variants allow iCloud Keychain migration to
///   other devices signed into the same Apple ID.
public enum KeychainAccessibility: Sendable, Hashable {
    /// `kSecAttrAccessibleWhenUnlocked`
    case whenUnlocked
    /// `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`
    case whenUnlockedThisDeviceOnly
    /// `kSecAttrAccessibleAfterFirstUnlock`
    case afterFirstUnlock
    /// `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`
    case afterFirstUnlockThisDeviceOnly
    /// `kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly`
    case whenPasscodeSetThisDeviceOnly

    var rawValue: CFString {
        switch self {
        case .whenUnlocked:
            return kSecAttrAccessibleWhenUnlocked
        case .whenUnlockedThisDeviceOnly:
            return kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        case .afterFirstUnlock:
            return kSecAttrAccessibleAfterFirstUnlock
        case .afterFirstUnlockThisDeviceOnly:
            return kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        case .whenPasscodeSetThisDeviceOnly:
            return kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly
        }
    }
}
