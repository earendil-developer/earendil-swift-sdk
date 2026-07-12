/// Requires a boolean to be `true`.
///
/// The "accept the terms & conditions" rule.
///
/// ```swift
/// IsTrue().validate(hasAcceptedTerms)
/// ```
public struct IsTrue: Validator {

    public init() {}

    public func validate(_ value: Bool) -> ValidationResult {
        value
            ? .valid
            : .invalid([.builtIn("is_true", "Must be accepted")])
    }
}
