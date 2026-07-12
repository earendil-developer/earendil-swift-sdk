import Foundation
import PersistenceFoundation
import RouterFoundation

public extension Router {

    /// Load a previously persisted navigation stack **without** any
    /// crash-loop protection.
    ///
    /// - Warning: A route that crashes on presentation combined with this
    ///   call produces an unrecoverable crash loop. Reserve for debug
    ///   flows, tests, or apps where you are certain no route can crash.
    ///   In production, prefer ``restoreSafely(from:key:options:)``.
    ///
    /// - Returns: The saved stack, or an empty array when no value exists
    ///   for `key`.
    static func restore(
        from store: PersistenceStore,
        key: StorageKey<PersistedStack<Route>>
    ) async throws -> [Route] {
        try await store.load(key)?.stack ?? []
    }

    /// Load a previously persisted navigation stack with crash-loop
    /// protection.
    ///
    /// The method runs the following algorithm:
    ///
    /// 1. Read the launch marker. If it is `true`, the previous launch
    ///    never reached ``markLaunchStable(store:options:)`` — treat this
    ///    boot as suspicious.
    /// 2. Read (and increment) the consecutive-crash counter.
    /// 3. If the counter reached ``CrashSafeRestoreOptions/maxConsecutiveCrashes``,
    ///    wipe the persisted stack, reset the counter, and return an empty
    ///    stack. The app starts fresh.
    /// 4. Otherwise (or when the previous launch was clean), decode the
    ///    persisted envelope, verify its ``PersistedStack/savedAt`` is
    ///    within ``CrashSafeRestoreOptions/stackTTL`` (if set), and return
    ///    the stack.
    /// 5. In every path, write the launch marker to `true` before
    ///    returning — the caller MUST invoke
    ///    ``markLaunchStable(store:options:)`` once the app has proven
    ///    itself stable so the next boot starts from a clean slate.
    ///
    /// - Returns: The stack to seed the router with. Empty when the
    ///   persisted stack was rejected for any reason (crash suspicion,
    ///   TTL expiry, no data, crash budget exhausted).
    static func restoreSafely(
        from store: PersistenceStore,
        key: StorageKey<PersistedStack<Route>>,
        options: CrashSafeRestoreOptions = CrashSafeRestoreOptions()
    ) async throws -> [Route] {
        let markerWasSet = (try? await store.load(options.launchMarkerKey)) ?? false

        // 1. Suspicious launch — either crashed, was OOM-killed, or force-quit
        //    before reaching stability. Increment the counter and decide
        //    whether we've exhausted our budget.
        if markerWasSet {
            let previousCount = (try? await store.load(options.crashCounterKey)) ?? 0
            let newCount = previousCount + 1

            if newCount >= options.maxConsecutiveCrashes {
                // Crash budget exhausted. Flush the persisted stack, reset
                // counters, and start clean. The user loses their nav
                // restore but the app becomes usable again.
                try? await store.remove(key)
                try? await store.save(0, for: options.crashCounterKey)
                try? await store.save(true, for: options.launchMarkerKey)
                return []
            }

            try? await store.save(newCount, for: options.crashCounterKey)
        }

        // 2. Mark this launch as in progress. Cleared by markLaunchStable().
        try? await store.save(true, for: options.launchMarkerKey)

        // 3. Load and TTL-check.
        guard let persisted = try await store.load(key) else {
            return []
        }

        if let ttl = options.stackTTL {
            let ttlSeconds = TimeInterval(ttl.components.seconds)
                + TimeInterval(ttl.components.attoseconds) * 1e-18
            let elapsed = Date.now.timeIntervalSince(persisted.savedAt)
            if elapsed > ttlSeconds {
                return []
            }
        }

        return persisted.stack
    }

    /// Signal that the current launch has stabilised.
    ///
    /// Clears the launch marker and resets the consecutive-crash counter,
    /// so the next relaunch is treated as clean. Call from a stable point
    /// in the app life-cycle:
    ///
    /// - After a short delay following boot (~3 seconds is a common
    ///   choice — long enough that most crashes on presentation would
    ///   have fired).
    /// - Or, more conservatively, on the user's first meaningful
    ///   interaction (a tap, a navigation, an authenticated request).
    ///
    /// Calling this method too early trades safety for latency — a route
    /// that crashes after `markLaunchStable` won't increment the counter
    /// on the next boot. Calling it too late is harmless.
    static func markLaunchStable(
        store: PersistenceStore,
        options: CrashSafeRestoreOptions = CrashSafeRestoreOptions()
    ) async {
        try? await store.save(false, for: options.launchMarkerKey)
        try? await store.save(0, for: options.crashCounterKey)
    }
}
