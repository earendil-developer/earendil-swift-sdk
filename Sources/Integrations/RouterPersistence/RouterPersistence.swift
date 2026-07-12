import Foundation

/// # RouterPersistence
///
/// Cross-target glue between ``RouterFoundation`` and ``PersistenceFoundation``.
///
/// The library provides two pieces:
/// - ``StatePersistingMiddleware`` — saves the router's navigation stack to
///   a ``PersistenceStore`` after every applied mutation.
/// - ``Router.restore(from:key:)`` — reads a persisted stack back into a
///   fresh router at boot time.
///
/// Together they let the app resume the user exactly where they left off
/// after a cold start — a native-feeling UX detail that is otherwise
/// noisy to wire up.
public enum RouterPersistence {
    public static let version = "1.0.0"
}
