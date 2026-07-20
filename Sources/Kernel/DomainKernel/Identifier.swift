import Foundation

/// A phantom-typed entity identifier.
///
/// `Identifier<Athlete>` and `Identifier<Workout>` are distinct types, so a
/// relation expressed as an id cannot be wired to the wrong entity by
/// mistake. Cross-aggregate relations in a domain should be expressed with
/// these ids rather than by embedding the other aggregate:
///
/// ```swift
/// struct Workout: Identifiable {
///     typealias ID = Identifier<Workout>
///     let id: ID
///     let athleteID: Identifier<Athlete>   // relation by id, typed
/// }
/// ```
///
/// The raw value is a `String` so the domain stays agnostic of how a backend
/// mints ids (UUID strings, nanoids, …).
public struct Identifier<Owner>: Hashable, Sendable, RawRepresentable {

    /// The backend-facing raw id, used verbatim.
    public let rawValue: String

    /// Wraps an id received from a backend or decoded from storage.
    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// Mints a new unique identifier (UUID-based) for locally-created entities.
    public static func unique() -> Self {
        Self(rawValue: UUID().uuidString)
    }
}

extension Identifier: Codable {

    /// Encodes as a single string value (no wrapper object).
    public init(from decoder: Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

extension Identifier: CustomStringConvertible {
    public var description: String { rawValue }
}
