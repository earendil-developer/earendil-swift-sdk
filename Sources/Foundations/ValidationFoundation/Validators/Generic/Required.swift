/// Requires an optional to be non-`nil`, then optionally validates the
/// unwrapped value.
///
/// ```swift
/// // Just presence:
/// Required<String>()
///
/// // Presence + rules on the unwrapped value:
/// Required<String> {
///     NotEmpty()
///     Email()
/// }
/// ```
///
/// A `nil` value fails with code `"required"`; a present value is handed to the
/// nested rules (which default to always-valid when the block is empty).
public struct Required<Wrapped>: Validator {

    public typealias Value = Wrapped?

    private let rule: Validation<Wrapped>

    /// Builds a presence rule, optionally validating the unwrapped value.
    public init(@ValidationBuilder<Wrapped> _ rule: () -> [any Validator<Wrapped>] = { [] }) {
        self.rule = Validation(rule())
    }

    public func validate(_ value: Wrapped?) -> ValidationResult {
        guard let value else {
            return .invalid([.builtIn("required", "Required")])
        }
        return rule.validate(value)
    }
}
