/// Applies a rule to **every element** of an array and aggregates the failures.
///
/// ```swift
/// // Every entered e-mail must be valid:
/// Each<String> {
///     NotEmpty()
///     Email()
/// }
/// ```
///
/// The result is valid only when every element passes; otherwise it carries the
/// union of all elements' failures, in element order.
public struct Each<Element>: Validator {

    public typealias Value = [Element]

    private let rule: Validation<Element>

    /// Builds a per-element rule from a declarative block.
    public init(@ValidationBuilder<Element> _ rule: () -> [any Validator<Element>]) {
        self.rule = Validation(rule())
    }

    public func validate(_ value: [Element]) -> ValidationResult {
        value.reduce(.valid) { $0 & rule.validate($1) }
    }
}
