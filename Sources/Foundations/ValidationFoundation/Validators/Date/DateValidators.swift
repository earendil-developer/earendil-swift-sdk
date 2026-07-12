import Foundation

/// Requires a date to be strictly in the past (before now).
public struct InPast: Validator {

    public init() {}

    public func validate(_ value: Date) -> ValidationResult {
        value < Date.now
            ? .valid
            : .invalid([.builtIn("in_past", "Must be in the past")])
    }
}

/// Requires a date to be strictly in the future (after now).
public struct InFuture: Validator {

    public init() {}

    public func validate(_ value: Date) -> ValidationResult {
        value > Date.now
            ? .valid
            : .invalid([.builtIn("in_future", "Must be in the future")])
    }
}

/// Requires a birth date to be at least `years` ago — an age gate.
///
/// Age is computed with the current calendar, so leap years and month/day
/// boundaries are handled correctly.
///
/// ```swift
/// MinimumAge(18).validate(birthDate)
/// ```
public struct MinimumAge: Validator {

    private let years: Int

    /// - Parameter years: The minimum age in whole years.
    public init(_ years: Int) {
        self.years = years
    }

    public func validate(_ value: Date) -> ValidationResult {
        let age = Calendar.current.dateComponents([.year], from: value, to: Date.now).year ?? 0
        return age >= years
            ? .valid
            : .invalid([.builtIn("minimum_age", "Must be at least \(years) years old")])
    }
}
