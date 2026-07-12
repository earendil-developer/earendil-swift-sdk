import Foundation

/// Requires a string to be a valid URL with a scheme and a host.
///
/// Parsed with `URLComponents` rather than a regex — it rejects the common
/// mistakes (missing scheme, no host, stray spaces) without the brittleness of
/// a hand-rolled pattern. Named `IsURL` to avoid clashing with `Foundation.URL`.
public struct IsURL: Validator {

    public init() {}

    public func validate(_ value: String) -> ValidationResult {
        if let components = URLComponents(string: value),
           let scheme = components.scheme, !scheme.isEmpty,
           let host = components.host, !host.isEmpty {
            return .valid
        }
        return .invalid([.builtIn("url", "Must be a valid URL")])
    }
}
