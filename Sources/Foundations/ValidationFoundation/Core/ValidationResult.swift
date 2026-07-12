/// The outcome of validating a value.
///
/// The result is **accumulating**: an invalid value reports *every* rule it
/// broke, not just the first one. That is the whole point for form UIs — a
/// password field wants to render the full requirement checklist and tick rows
/// off as the user types, which is impossible with fail-fast semantics.
public enum ValidationResult: Sendable, Hashable {

    /// The value satisfied every rule.
    case valid

    /// The value broke one or more rules.
    ///
    /// The array preserves the order in which rules were declared, so a UI can
    /// present failures in a stable, author-controlled sequence.
    case invalid([ValidationFailure])

    // MARK: - Convenience

    /// `true` when the result is ``valid``.
    public var isValid: Bool {
        if case .valid = self { return true }
        return false
    }

    /// The failures for an ``invalid(_:)`` result, or an empty array when valid.
    public var failures: [ValidationFailure] {
        if case .invalid(let failures) = self { return failures }
        return []
    }

    // MARK: - Combination

    /// Merges two results, concatenating failures.
    ///
    /// `valid & valid` is `valid`; anything else is `invalid` carrying the
    /// union of both sides' failures (left-hand first). This is the operator
    /// ``Validation`` uses internally to fold a rule set into one result.
    public static func & (lhs: ValidationResult, rhs: ValidationResult) -> ValidationResult {
        switch (lhs, rhs) {
        case (.valid, .valid):
            return .valid
        default:
            return .invalid(lhs.failures + rhs.failures)
        }
    }
}
