/// Requires a string to look like an e-mail address.
///
/// The check is intentionally **pragmatic**, not RFC 5322-complete: one `@`,
/// a non-empty local part, and a domain with at least one dot and a two-plus
/// letter TLD. That rejects the mistakes users actually make (missing `@`,
/// trailing dot, spaces) without falsely rejecting real addresses. The only
/// authoritative validation of an e-mail is sending mail to it.
public struct Email: Validator {

    private static let pattern = #"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#

    public init() {}

    public func validate(_ value: String) -> ValidationResult {
        let matches = (try? Swift.Regex(Self.pattern)).map { value.wholeMatch(of: $0) != nil } ?? false
        return matches
            ? .valid
            : .invalid([.builtIn("email", "Must be a valid e-mail address")])
    }
}
