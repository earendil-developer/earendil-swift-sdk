import Foundation

/// A single analytics event as observed by the app.
///
/// Events are pure value types so they can be dispatched, batched,
/// serialised, and captured in tests without side effects. The `timestamp`
/// is captured at construction time — providers may re-stamp on send but
/// the origin timing is preserved.
public struct AnalyticsEvent: Sendable, Hashable {

    public let name: String
    public let properties: AnalyticsProperties
    public let timestamp: Date

    public init(
        name: String,
        properties: AnalyticsProperties = [:],
        timestamp: Date = .now
    ) {
        self.name = name
        self.properties = properties
        self.timestamp = timestamp
    }
}
