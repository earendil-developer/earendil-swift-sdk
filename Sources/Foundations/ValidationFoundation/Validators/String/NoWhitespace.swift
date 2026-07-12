/// Requires a string to contain no whitespace at all.
///
/// Useful for usernames, slugs, coupon codes, and similar tokens where a space
/// anywhere is invalid.
public struct NoWhitespace: Validator {

    public init() {}

    public func validate(_ value: String) -> ValidationResult {
        value.contains(where: \.isWhitespace)
            ? .invalid([.builtIn("no_whitespace", "Must not contain whitespace")])
            : .valid
    }
}
