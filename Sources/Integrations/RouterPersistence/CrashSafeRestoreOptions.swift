import Foundation
import PersistenceFoundation

/// Configuration for the crash-safe restore path.
///
/// Restoring the navigation stack blindly at cold-start is the classic
/// route to a **crash loop**: if a route in the persisted stack throws or
/// crashes on presentation, the very next launch will replay the same
/// stack and reproduce the crash — the user is permanently locked out.
///
/// ``CrashSafeRestoreOptions`` bundles the three defence-in-depth
/// mechanisms ``Router/restoreSafely(from:key:options:)`` uses to avoid
/// that scenario:
///
/// 1. **Launch marker** — a boolean written to persistence *before* the
///    UI mounts and cleared once the app has proven itself stable (via
///    ``Router/markLaunchStable(store:options:)``). If the marker is
///    still `true` at boot, the previous launch never reached stability
///    (crash, force-kill during boot, OOM). Rather than trust the stack,
///    the restore short-circuits or falls through the crash-counter path.
///
/// 2. **Consecutive-crash counter** — increments each time the launch
///    marker is found true at boot. Once the counter crosses
///    ``maxConsecutiveCrashes``, the persisted stack is wiped and the app
///    starts fresh — the user loses their nav restore but reclaims a
///    working app.
///
/// 3. **TTL** — optional. Rejects a stack older than ``stackTTL``. Users
///    rarely expect to resume exactly where they were three days ago;
///    filtering out stale stacks reduces exposure to schema drift and
///    routes referring to now-invalid IDs.
public struct CrashSafeRestoreOptions: Sendable {

    /// Key holding the "boot in progress" flag. Set to `true` at the
    /// start of ``Router/restoreSafely(from:key:options:)``, cleared by
    /// ``Router/markLaunchStable(store:options:)``.
    public let launchMarkerKey: StorageKey<Bool>

    /// Key holding the count of consecutive suspicious launches.
    public let crashCounterKey: StorageKey<Int>

    /// The number of suspicious launches after which the persisted stack
    /// is wiped. `2` is a sensible default: allow one glitchy boot,
    /// bail out on the second.
    public let maxConsecutiveCrashes: Int

    /// If set, stacks older than this duration are rejected. `nil` means
    /// no TTL.
    public let stackTTL: Duration?

    public init(
        launchMarkerKey: StorageKey<Bool> = StorageKey<Bool>("router.launch.inProgress"),
        crashCounterKey: StorageKey<Int> = StorageKey<Int>("router.launch.crashCount"),
        maxConsecutiveCrashes: Int = 2,
        stackTTL: Duration? = nil
    ) {
        precondition(maxConsecutiveCrashes >= 1, "maxConsecutiveCrashes must be >= 1")
        self.launchMarkerKey = launchMarkerKey
        self.crashCounterKey = crashCounterKey
        self.maxConsecutiveCrashes = maxConsecutiveCrashes
        self.stackTTL = stackTTL
    }
}
