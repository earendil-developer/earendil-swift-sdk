import Foundation

/// A composite rule that passes when **at least one** child rule passes (OR).
///
/// The counterpart to ``Validation`` (which is AND). Because an OR can fail for
/// several independent reasons at once, a failing `AnyOf` collapses to a single
/// summary failure rather than leaking every branch's failures:
///
/// ```swift
/// // Accept either an e-mail address or an E.164 phone number.
/// let contact = AnyOf<String>(code: "contact", message: "Enter an e-mail or phone number") {
///     Email()
///     Regex("^\\+[1-9]\\d{6,14}$", code: "phone", message: "Invalid phone number")
/// }
/// ```
public struct AnyOf<Value>: Validator {

    private let code: String
    private let message: LocalizedStringResource
    private let rules: [any Validator<Value>]

    /// Builds an OR rule from a declarative block.
    ///
    /// - Parameters:
    ///   - code: The ``ValidationFailure/code`` reported when no branch passes.
    ///   - message: The localized ``ValidationFailure/message`` reported when no
    ///     branch passes — supply a resource pointing at your app bundle.
    ///   - rules: The alternatives to try, in order.
    public init(
        code: String,
        message: LocalizedStringResource,
        @ValidationBuilder<Value> _ rules: () -> [any Validator<Value>]
    ) {
        self.code = code
        self.message = message
        self.rules = rules()
    }

    public func validate(_ value: Value) -> ValidationResult {
        for rule in rules where rule.isValid(value) {
            return .valid
        }
        return .invalid([ValidationFailure(code: code, message: message)])
    }
}
