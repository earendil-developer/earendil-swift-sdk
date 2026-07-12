/// Requires a string to hold at least one non-whitespace character.
///
/// A blank field — empty, or made only of spaces / tabs / newlines — fails.
/// This matches the intent behind "required" form fields, where a string of
/// spaces is not a real answer. Use ``NoWhitespace`` if you instead want to
/// forbid whitespace entirely.
public struct NotEmpty: Validator {

    public init() {}

    public func validate(_ value: String) -> ValidationResult {
        value.allSatisfy(\.isWhitespace)   // true for the empty string too
            ? .invalid([.builtIn("not_empty", "Must not be empty")])
            : .valid
    }
}
