/// Requires a collection to contain at least one element.
///
/// ```swift
/// NotEmptyCollection<[Tag]>()   // "select at least one tag"
/// ```
public struct NotEmptyCollection<Value: Collection>: Validator {

    public init() {}

    public func validate(_ value: Value) -> ValidationResult {
        value.isEmpty
            ? .invalid([.builtIn("not_empty_collection", "Must not be empty")])
            : .valid
    }
}

/// Requires a collection's element count to fall within a closed range.
///
/// ```swift
/// CountRange<[Photo]>(1...5)   // "between 1 and 5 photos"
/// ```
public struct CountRange<Value: Collection>: Validator {

    private let range: ClosedRange<Int>

    /// - Parameter range: The inclusive range of acceptable element counts.
    public init(_ range: ClosedRange<Int>) {
        self.range = range
    }

    public func validate(_ value: Value) -> ValidationResult {
        range.contains(value.count)
            ? .valid
            : .invalid([.builtIn("count_range", "Must contain between \(range.lowerBound) and \(range.upperBound) items")])
    }
}
