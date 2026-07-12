import Foundation

/// A single, typed value carried by an ``AnalyticsEvent``'s properties.
///
/// The library restricts property values to a JSON-serialisable subset so
/// that any provider can encode them without losing fidelity. Providers
/// that support richer types (URLs, enums) should map through their
/// canonical `String` representation at the boundary.
///
/// The enum conforms to the common `ExpressibleBy*Literal` protocols so
/// property dictionaries can be written as concisely as native Swift
/// dictionaries:
///
/// ```swift
/// let properties: AnalyticsProperties = [
///     "source":  "email",
///     "count":   3,
///     "revenue": 12.5,
///     "premium": true
/// ]
/// ```
public enum AnalyticsValue: Sendable, Hashable,
    ExpressibleByStringLiteral,
    ExpressibleByIntegerLiteral,
    ExpressibleByFloatLiteral,
    ExpressibleByBooleanLiteral,
    ExpressibleByNilLiteral {

    case string(String)
    case int(Int)
    case double(Double)
    case bool(Bool)
    case date(Date)
    case null

    // MARK: - Literal conformances

    public init(stringLiteral value: String)  { self = .string(value) }
    public init(integerLiteral value: Int)    { self = .int(value) }
    public init(floatLiteral value: Double)   { self = .double(value) }
    public init(booleanLiteral value: Bool)   { self = .bool(value) }
    public init(nilLiteral: ())               { self = .null }

    // MARK: - Convenience accessors

    public var stringValue: String? { if case .string(let v) = self { v } else { nil } }
    public var intValue: Int?       { if case .int(let v) = self { v } else { nil } }
    public var doubleValue: Double? { if case .double(let v) = self { v } else { nil } }
    public var boolValue: Bool?     { if case .bool(let v) = self { v } else { nil } }
    public var dateValue: Date?     { if case .date(let v) = self { v } else { nil } }
    public var isNull: Bool         { if case .null = self { true } else { false } }
}
