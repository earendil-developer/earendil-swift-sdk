import SwiftUI
import CoreGraphics

// MARK: - Token section

/// A self-contained group of design tokens (colors, spacing, motion…) that can
/// be decoded on its own and always has a sensible baked-in default.
///
/// Two properties make the whole foundation composable and resilient to
/// partial data:
///
/// - **Every section ships a `.default`.** Designers rarely hand over *all* the
///   values `DesignFoundation` knows about. Any key a client omits falls back
///   to the section's default rather than failing the whole parse.
/// - **Every section decodes in isolation.** A section can be instantiated from
///   its own JSON fragment (``init(json:)``) or as part of a full theme file —
///   the behaviour is identical, and missing fields resolve the same way.
public protocol DesignTokenSection: Decodable, Sendable {
    /// The baked-in fallback used for any value the caller doesn't provide.
    static var `default`: Self { get }
}

public extension DesignTokenSection {
    /// Decode this section from its own JSON fragment. Absent keys fall back to
    /// ``default``; a present-but-malformed value still throws.
    init(json data: Data) throws {
        self = try JSONDecoder().decode(Self.self, from: data)
    }
}

// MARK: - Dictionary fallback helpers

extension Dictionary where Key == String {
    /// The value at `key`, or `fallback` when the key is absent.
    func value(_ key: String, or fallback: Value) -> Value {
        self[key] ?? fallback
    }

    /// Every entry whose key is *not* one of the section's named slots — the
    /// open-ended `custom` escape hatch each scale exposes.
    func customKeys(excluding known: Set<String>) -> [String: Value] {
        filter { !known.contains($0.key) }
    }
}

// MARK: - ColorToken decoding

extension ColorToken: Decodable {
    /// Decodes from a single hex string (e.g. `"#0066FF"`). A malformed value
    /// throws ``DesignFoundationError/invalidColor(value:path:)`` carrying the
    /// coding path so the caller can point at the offending key.
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let hex = try container.decode(String.self)
        guard let color = Color(hex: hex) else {
            let path = container.codingPath.map(\.stringValue).joined(separator: ".")
            throw DesignFoundationError.invalidColor(value: hex, path: path)
        }
        self.init(hex: hex, color: color)
    }
}

// MARK: - Font.Weight mapping

extension Font.Weight {
    /// Maps a design-token weight name (`"semibold"`, `"semi-bold"`, …) to a
    /// SwiftUI `Font.Weight`. Unknown or `nil` names resolve to `.regular`.
    static func designToken(_ raw: String?) -> Font.Weight {
        switch (raw ?? "regular").lowercased() {
        case "ultralight", "ultra-light": return .ultraLight
        case "thin":                       return .thin
        case "light":                      return .light
        case "regular", "normal", "":      return .regular
        case "medium":                     return .medium
        case "semibold", "semi-bold":      return .semibold
        case "bold":                       return .bold
        case "heavy":                      return .heavy
        case "black":                      return .black
        default:                           return .regular
        }
    }
}
