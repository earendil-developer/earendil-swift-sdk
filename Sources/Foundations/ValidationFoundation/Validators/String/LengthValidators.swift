/// Requires a string to contain **at least** `minimum` characters.
///
/// Length is measured in `Character`s (grapheme clusters), so "é" and "👨‍👩‍👧"
/// each count as one — the count a user perceives.
public struct MinLength: Validator {

    private let minimum: Int

    /// - Parameter minimum: The smallest acceptable character count.
    public init(_ minimum: Int) {
        self.minimum = minimum
    }

    public func validate(_ value: String) -> ValidationResult {
        value.count >= minimum
            ? .valid
            : .invalid([.builtIn("min_length", "Must be at least \(minimum) characters")])
    }
}

/// Requires a string to contain **at most** `maximum` characters.
public struct MaxLength: Validator {

    private let maximum: Int

    /// - Parameter maximum: The largest acceptable character count.
    public init(_ maximum: Int) {
        self.maximum = maximum
    }

    public func validate(_ value: String) -> ValidationResult {
        value.count <= maximum
            ? .valid
            : .invalid([.builtIn("max_length", "Must be at most \(maximum) characters")])
    }
}

/// Requires a string's character count to fall within a closed range.
///
/// ```swift
/// LengthRange(3...20)
/// ```
public struct LengthRange: Validator {

    private let range: ClosedRange<Int>

    /// - Parameter range: The inclusive range of acceptable character counts.
    public init(_ range: ClosedRange<Int>) {
        self.range = range
    }

    public func validate(_ value: String) -> ValidationResult {
        range.contains(value.count)
            ? .valid
            : .invalid([.builtIn("length_range", "Must be between \(range.lowerBound) and \(range.upperBound) characters")])
    }
}
