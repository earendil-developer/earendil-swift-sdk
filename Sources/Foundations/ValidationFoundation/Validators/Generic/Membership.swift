/// Requires a value to be one of an allowed set (a whitelist).
///
/// ```swift
/// OneOf(["EUR", "USD", "GBP"])
/// ```
public struct OneOf<Value: Equatable & Sendable>: Validator {

    private let allowed: [Value]

    /// - Parameter allowed: The values that pass.
    public init(_ allowed: [Value]) {
        self.allowed = allowed
    }

    public func validate(_ value: Value) -> ValidationResult {
        allowed.contains(value)
            ? .valid
            : .invalid([.builtIn("one_of", "Not an allowed value")])
    }
}

/// Requires a value to be absent from a forbidden set (a blacklist).
///
/// ```swift
/// NotOneOf(["admin", "root"])
/// ```
public struct NotOneOf<Value: Equatable & Sendable>: Validator {

    private let forbidden: [Value]

    /// - Parameter forbidden: The values that fail.
    public init(_ forbidden: [Value]) {
        self.forbidden = forbidden
    }

    public func validate(_ value: Value) -> ValidationResult {
        forbidden.contains(value)
            ? .invalid([.builtIn("not_one_of", "This value is not allowed")])
            : .valid
    }
}
