/// # ValidationFoundation
///
/// A tiny, UI-agnostic engine for validating values by **composing rules**.
///
/// The foundation ships:
///
/// - ``Validator`` — the one-method contract every rule satisfies. Pure and
///   synchronous: a validator is a *calculation*, never an effect.
/// - ``ValidationResult`` / ``ValidationFailure`` — an **accumulating** result.
///   A failing value reports *every* broken rule at once, not just the first —
///   exactly what a password checklist UI needs ("✓ 8 characters, ✗ 1 digit").
/// - ``Validation`` — the composite entry point, built with a `@resultBuilder`
///   so rules read as a declarative list.
/// - Ready-made string rules (``MinLength``, ``ContainsDigit``,
///   ``ContainsUppercase``, ``Email`` …) plus the generic escape hatches
///   ``Predicate`` and ``AnyOf``.
///
/// ## Example
///
/// ```swift
/// let password = Validation<String> {
///     NotEmpty()
///     MinLength(8)
///     ContainsUppercase()
///     ContainsLowercase()
///     ContainsDigit()
///     ContainsSpecialCharacter()
/// }
///
/// switch password.validate(input) {
/// case .valid:
///     submit()
/// case .invalid(let failures):
///     // `failures` lists *all* unmet rules — drive the checklist from them.
///     show(failures)
/// }
/// ```
///
/// ## Design principle — semantic failures, localized copy
///
/// Every ``ValidationFailure`` carries a stable ``ValidationFailure/code``
/// (e.g. `"min_length"`) alongside a ``ValidationFailure/message`` typed as a
/// `LocalizedStringResource`. For built-in rules **the catalog key *is* the
/// `code`** — a single identifier — and the resource's `defaultValue` carries
/// the English fallback plus any interpolated arguments. So `Text(failure.message)`
/// is localized out of the box (including plurals like "1 character" vs
/// "8 caractères"), and a missing translation degrades to real English, never to
/// the raw `min_length` key. App-defined rules (``Predicate``, ``AnyOf``,
/// ``Regex``) supply their own resource pointing at the app bundle.
///
/// The `code` remains the identity and override point: it never changes across
/// locales, drives per-rule checklists, and lets an app that wants bespoke copy
/// ignore `message` and switch on `code` instead.
public enum ValidationFoundation {
    /// The current ValidationFoundation package version.
    public static let version = "1.0.0"
}
