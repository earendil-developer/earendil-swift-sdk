/// Requires a string to start with a given prefix.
public struct HasPrefix: Validator {

    private let prefix: String

    /// - Parameter prefix: The required leading substring.
    public init(_ prefix: String) {
        self.prefix = prefix
    }

    public func validate(_ value: String) -> ValidationResult {
        value.hasPrefix(prefix)
            ? .valid
            : .invalid([.builtIn("has_prefix", "Must start with \(prefix)")])
    }
}

/// Requires a string to end with a given suffix.
public struct HasSuffix: Validator {

    private let suffix: String

    /// - Parameter suffix: The required trailing substring.
    public init(_ suffix: String) {
        self.suffix = suffix
    }

    public func validate(_ value: String) -> ValidationResult {
        value.hasSuffix(suffix)
            ? .valid
            : .invalid([.builtIn("has_suffix", "Must end with \(suffix)")])
    }
}

/// Requires a string to contain a given substring.
public struct Contains: Validator {

    private let substring: String

    /// - Parameter substring: The substring that must be present.
    public init(_ substring: String) {
        self.substring = substring
    }

    public func validate(_ value: String) -> ValidationResult {
        value.contains(substring)
            ? .valid
            : .invalid([.builtIn("contains", "Must contain \(substring)")])
    }
}
