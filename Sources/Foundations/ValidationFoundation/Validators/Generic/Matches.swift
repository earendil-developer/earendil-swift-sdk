/// Requires a value to equal another — the cross-field rule.
///
/// The archetypal use is password confirmation: capture the source field's
/// current value and check the confirmation field against it.
///
/// ```swift
/// // On the "confirm password" field:
/// Matches(password, code: "password_confirmation")
/// ```
///
/// In SwiftUI the rule is re-created each `body` pass with the latest source
/// value, so it always compares against the current input.
public struct Matches<Value: Equatable & Sendable>: Validator {

    private let other: Value
    private let code: String

    /// - Parameters:
    ///   - other: The value `value` must equal.
    ///   - code: The ``ValidationFailure/code`` reported on mismatch. Override
    ///     it to distinguish multiple match rules on one form.
    public init(_ other: Value, code: String = "matches") {
        self.other = other
        self.code = code
    }

    public func validate(_ value: Value) -> ValidationResult {
        value == other
            ? .valid
            : .invalid([ValidationFailure(
                code: code,
                message: .validation("matches", "Values do not match"))])
    }
}
