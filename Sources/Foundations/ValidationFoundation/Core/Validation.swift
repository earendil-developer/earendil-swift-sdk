/// A composite rule that requires **all** of its child rules to pass, and
/// accumulates the failures of those that don't.
///
/// This is the primary entry point of the foundation. Build it declaratively:
///
/// ```swift
/// let username = Validation<String> {
///     NotEmpty()
///     LengthRange(3...20)
///     Regex("^[a-z0-9_]+$", code: "username_charset",
///           message: "Only lowercase letters, digits and underscores")
/// }
/// ```
///
/// Because a `Validation` is itself a ``Validator``, it composes: a compound
/// rule can be dropped straight into another builder block.
public struct Validation<Value>: Validator {

    private let rules: [any Validator<Value>]

    /// Builds a compound rule from a declarative block.
    public init(@ValidationBuilder<Value> _ rules: () -> [any Validator<Value>]) {
        self.rules = rules()
    }

    /// Builds a compound rule from an explicit list of rules.
    public init(_ rules: [any Validator<Value>]) {
        self.rules = rules
    }

    public func validate(_ value: Value) -> ValidationResult {
        rules.reduce(.valid) { $0 & $1.validate(value) }
    }
}
