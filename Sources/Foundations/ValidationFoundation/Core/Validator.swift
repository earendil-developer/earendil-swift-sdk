/// The contract every validation rule satisfies.
///
/// A validator is a **pure, synchronous function** from a value to a
/// ``ValidationResult``. It performs no I/O and holds no mutable state, which
/// is what lets rules be freely composed, reused, and tested in isolation.
///
/// Conforming types are typically small value types:
///
/// ```swift
/// struct NoLeadingSpace: Validator {
///     func validate(_ value: String) -> ValidationResult {
///         value.hasPrefix(" ")
///             ? .invalid([ValidationFailure(code: "no_leading_space",
///                                           message: "Must not start with a space")])
///             : .valid
///     }
/// }
/// ```
///
/// The primary associated type means you can talk about a rule existentially —
/// `any Validator<String>` — which is how ``Validation`` stores a heterogeneous
/// list of rules over the same value.
///
/// For work that genuinely needs an effect (e.g. checking username uniqueness
/// against a server), keep it out of the `Validator` graph and run it
/// separately — this foundation stays deliberately synchronous.
public protocol Validator<Value>: Sendable {

    /// The type of value this rule inspects.
    associatedtype Value

    /// Evaluates `value` against this rule.
    ///
    /// - Returns: ``ValidationResult/valid`` when the rule is satisfied, or
    ///   ``ValidationResult/invalid(_:)`` carrying one or more failures.
    func validate(_ value: Value) -> ValidationResult
}

public extension Validator {

    /// Convenience: `true` when `value` satisfies the rule.
    ///
    /// Use this at call sites that only care *whether* a value passes and not
    /// *why* it failed.
    func isValid(_ value: Value) -> Bool {
        validate(value).isValid
    }
}
