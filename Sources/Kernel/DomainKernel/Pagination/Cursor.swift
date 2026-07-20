import Foundation

/// An opaque, phantom-typed pagination cursor.
///
/// Minted by the backend and passed back verbatim to fetch the next page —
/// stable under concurrent inserts/deletes, unlike a numeric offset. The
/// phantom `Item` keeps cursors from different collections apart at compile
/// time (`Cursor<Workout>` is not a `Cursor<Message>`).
public struct Cursor<Item>: Hashable, Sendable, RawRepresentable {

    /// The backend-minted token, used verbatim.
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}

extension Cursor: Codable {

    /// Encodes as a single string value (no wrapper object).
    public init(from decoder: Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
