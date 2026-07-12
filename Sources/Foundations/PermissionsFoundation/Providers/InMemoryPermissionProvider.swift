import Foundation

/// An actor-backed provider with mutable per-kind state.
///
/// Ideal for tests (seed statuses, flip them mid-test), previews
/// (simulate every authorization branch without touching the system), and
/// debug menus (toggle live in the running app).
///
/// Unlisted kinds default to ``PermissionStatus/notDetermined`` — matching
/// the initial state of a freshly installed app.
///
/// ```swift
/// enum Cap: Hashable, Sendable { case camera, mic }
///
/// let provider = InMemoryPermissionProvider<Cap>(statuses: [.camera: .granted])
/// #expect(await provider.status(of: .camera) == .granted)
/// #expect(await provider.status(of: .mic)    == .notDetermined)
///
/// await provider.set(.denied, for: .camera)
/// #expect(await provider.request(.camera) == .denied)
/// ```
public actor InMemoryPermissionProvider<Kind: Hashable & Sendable>: PermissionProvider {

    /// Result returned by ``request(_:)`` when the current status is
    /// ``PermissionStatus/notDetermined``. Defaults to ``PermissionStatus/granted``
    /// — the happy path most previews and tests want.
    public var promptResult: PermissionStatus

    private var statuses: [Kind: PermissionStatus]

    public init(
        statuses: [Kind: PermissionStatus] = [:],
        promptResult: PermissionStatus = .granted
    ) {
        self.statuses = statuses
        self.promptResult = promptResult
    }

    // MARK: - PermissionProvider

    public func status(of kind: Kind) -> PermissionStatus {
        statuses[kind] ?? .notDetermined
    }

    public func request(_ kind: Kind) -> PermissionStatus {
        let current = statuses[kind] ?? .notDetermined
        guard current.isPromptable else { return current }
        statuses[kind] = promptResult
        return promptResult
    }

    // MARK: - Test / preview affordances

    /// Overwrite the status of `kind` — bypasses the prompt logic.
    public func set(_ status: PermissionStatus, for kind: Kind) {
        statuses[kind] = status
    }

    /// Reconfigure the value ``request(_:)`` will return when transitioning
    /// out of ``PermissionStatus/notDetermined``.
    public func setPromptResult(_ status: PermissionStatus) {
        self.promptResult = status
    }

    /// Remove every stored status — every kind will read as
    /// ``PermissionStatus/notDetermined`` again.
    public func reset() {
        statuses.removeAll()
    }
}
