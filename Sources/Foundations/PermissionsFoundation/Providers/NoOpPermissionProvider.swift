import Foundation

/// A static provider that returns the same ``PermissionStatus`` for every
/// kind and every call.
///
/// Handy as a placeholder in composition roots that haven't wired the real
/// backend yet, and as a "no capability gating" fallback in previews.
///
/// - Pass ``PermissionStatus/granted`` (the default) to make every gate
///   permissive — the middleware effectively becomes a no-op.
/// - Pass ``PermissionStatus/denied`` to lock everything down, e.g. in a
///   preview that wants to test the "denied" UX branch.
public struct NoOpPermissionProvider<Kind: Hashable & Sendable>: PermissionProvider {

    private let fixedStatus: PermissionStatus

    public init(status: PermissionStatus = .granted) {
        self.fixedStatus = status
    }

    public func status(of kind: Kind) async -> PermissionStatus { fixedStatus }
    public func request(_ kind: Kind) async -> PermissionStatus { fixedStatus }
}
