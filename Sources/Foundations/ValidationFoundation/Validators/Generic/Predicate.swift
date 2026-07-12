import Foundation

/// The universal escape hatch: a rule from any boolean closure.
///
/// Reach for this when no built-in rule fits and writing a dedicated
/// ``Validator`` type would be overkill:
///
/// ```swift
/// Predicate<String>(code: "no_reserved_word",
///                   message: "This word is reserved") { !reserved.contains($0) }
/// ```
///
/// - Note: The closure must be pure and `Sendable` — it is held for the
///   lifetime of the rule and may be called from any isolation domain.
public struct Predicate<Value>: Validator {

    private let code: String
    private let message: LocalizedStringResource
    private let isSatisfied: @Sendable (Value) -> Bool

    /// Creates a predicate rule.
    ///
    /// - Parameters:
    ///   - code: The stable ``ValidationFailure/code`` reported on failure.
    ///   - message: The localized ``ValidationFailure/message`` reported on
    ///     failure — supply a resource pointing at your app bundle.
    ///   - isSatisfied: Returns `true` when `value` is valid.
    public init(
        code: String,
        message: LocalizedStringResource,
        _ isSatisfied: @escaping @Sendable (Value) -> Bool
    ) {
        self.code = code
        self.message = message
        self.isSatisfied = isSatisfied
    }

    public func validate(_ value: Value) -> ValidationResult {
        isSatisfied(value)
            ? .valid
            : .invalid([ValidationFailure(code: code, message: message)])
    }
}
