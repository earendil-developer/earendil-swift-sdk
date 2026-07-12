/// Requires a value to fall within a closed range.
///
/// Works on any `Comparable` — `Int`, `Double`, `Date`, `String`… Named
/// `InRange` (not `Range`) to avoid shadowing the standard library's `Range`.
///
/// ```swift
/// InRange(0...100)   // a percentage
/// ```
public struct InRange<Value: Comparable & Sendable>: Validator {

    private let range: ClosedRange<Value>

    /// - Parameter range: The inclusive range of acceptable values.
    public init(_ range: ClosedRange<Value>) {
        self.range = range
    }

    public func validate(_ value: Value) -> ValidationResult {
        range.contains(value)
            ? .valid
            : .invalid([.builtIn("in_range", "Must be between \(String(describing: range.lowerBound)) and \(String(describing: range.upperBound))")])
    }
}

/// Requires a value to be **greater than or equal to** a minimum.
public struct Min<Value: Comparable & Sendable>: Validator {

    private let minimum: Value

    /// - Parameter minimum: The smallest acceptable value (inclusive).
    public init(_ minimum: Value) {
        self.minimum = minimum
    }

    public func validate(_ value: Value) -> ValidationResult {
        value >= minimum
            ? .valid
            : .invalid([.builtIn("min_value", "Must be at least \(String(describing: minimum))")])
    }
}

/// Requires a value to be **less than or equal to** a maximum.
public struct Max<Value: Comparable & Sendable>: Validator {

    private let maximum: Value

    /// - Parameter maximum: The largest acceptable value (inclusive).
    public init(_ maximum: Value) {
        self.maximum = maximum
    }

    public func validate(_ value: Value) -> ValidationResult {
        value <= maximum
            ? .valid
            : .invalid([.builtIn("max_value", "Must be at most \(String(describing: maximum))")])
    }
}
