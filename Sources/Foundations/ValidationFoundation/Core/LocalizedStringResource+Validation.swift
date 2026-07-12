import Foundation

extension LocalizedStringResource {

    /// Builds a message keyed by a **stable code** (not the English phrase),
    /// resolved against this module's `Validation` string catalog.
    ///
    /// The `defaultValue` carries both the English fallback *and* the
    /// interpolated arguments — so if the catalog entry (or a whole locale) is
    /// missing, the user still sees real English copy, never the raw `key`.
    static func validation(_ key: StaticString, _ defaultValue: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(
            key,
            defaultValue: defaultValue,
            table: "Validation",
            bundle: .atURL(Bundle.module.bundleURL)
        )
    }
}

extension ValidationFailure {

    /// Makes a failure for a built-in rule, where the **catalog key and the
    /// ``ValidationFailure/code`` are one and the same** identifier.
    ///
    /// ```swift
    /// .builtIn("min_length", "Must be at least \(minimum) characters")
    /// ```
    static func builtIn(_ code: StaticString, _ message: String.LocalizationValue) -> ValidationFailure {
        ValidationFailure(code: code.description, message: .validation(code, message))
    }
}
