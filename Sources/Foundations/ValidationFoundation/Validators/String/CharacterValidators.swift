/// Requires at least one uppercase letter (`A`, `É`, …).
public struct ContainsUppercase: Validator {

    public init() {}

    public func validate(_ value: String) -> ValidationResult {
        value.contains(where: \.isUppercase)
            ? .valid
            : .invalid([.builtIn("contains_uppercase", "Must contain an uppercase letter")])
    }
}

/// Requires at least one lowercase letter (`a`, `é`, …).
public struct ContainsLowercase: Validator {

    public init() {}

    public func validate(_ value: String) -> ValidationResult {
        value.contains(where: \.isLowercase)
            ? .valid
            : .invalid([.builtIn("contains_lowercase", "Must contain a lowercase letter")])
    }
}

/// Requires at least one digit (`0`–`9` and other numeric scalars).
public struct ContainsDigit: Validator {

    public init() {}

    public func validate(_ value: String) -> ValidationResult {
        value.contains(where: \.isNumber)
            ? .valid
            : .invalid([.builtIn("contains_digit", "Must contain a digit")])
    }
}

/// Requires at least one special character — anything that is neither a
/// letter, a digit, nor whitespace (e.g. `!`, `@`, `#`).
public struct ContainsSpecialCharacter: Validator {

    public init() {}

    public func validate(_ value: String) -> ValidationResult {
        let hasSpecial = value.contains { !$0.isLetter && !$0.isNumber && !$0.isWhitespace }
        return hasSpecial
            ? .valid
            : .invalid([.builtIn("contains_special_character", "Must contain a special character")])
    }
}
