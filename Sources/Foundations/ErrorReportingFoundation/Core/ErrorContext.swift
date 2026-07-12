import Foundation

/// Structured metadata attached to a reported error.
///
/// Every provider exposes some notion of *tags* (indexed, low-cardinality
/// filters) and *extras* (arbitrary key-value payload). This struct is the
/// intersection — adapters map each field to the vendor's terminology.
///
/// Values are constrained to `String` on purpose: JSON safety, no
/// accidental capture of non-`Sendable` types, and cheap encoding at the
/// reporter boundary.
public struct ErrorContext: Sendable, Hashable {

    /// Low-cardinality, searchable filters. Values SHOULD come from a
    /// bounded set (e.g. `feature_area: "checkout"`).
    public let tags: [String: String]

    /// Arbitrary supplementary payload. High-cardinality values (IDs,
    /// URLs, request bodies) belong here rather than in ``tags``.
    public let extras: [String: String]

    /// The user identity associated with the report at the moment it is
    /// captured. Overrides any user set via
    /// ``ErrorReporter/setUser(_:traits:)``.
    public let userID: String?

    public init(
        tags: [String: String] = [:],
        extras: [String: String] = [:],
        userID: String? = nil
    ) {
        self.tags = tags
        self.extras = extras
        self.userID = userID
    }

    /// Empty context — the default when the caller doesn't supply one.
    public static let empty = ErrorContext()

    /// Returns a new context with `other`'s values merged on top of this
    /// one. Handy for layered contexts (global → feature → per-call).
    public func merging(_ other: ErrorContext) -> ErrorContext {
        ErrorContext(
            tags: tags.merging(other.tags) { _, new in new },
            extras: extras.merging(other.extras) { _, new in new },
            userID: other.userID ?? userID
        )
    }
}
