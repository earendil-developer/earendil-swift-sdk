import Foundation

/// A single unmet rule.
///
/// A failure pairs a **stable, machine-readable ``code``** with a
/// **localized ``message``**. The `code` is the anchor everything else keys
/// off — presentation code, tests, and per-rule checklists match on it, and it
/// never changes across locales. The `message` is a ``LocalizedStringResource``
/// so `Text`/`Label` render it in the user's language for free.
///
/// Failures are `Identifiable` and `Hashable` **on their ``code`` alone** — two
/// failures with the same code are the same failure regardless of the resolved
/// message text. That keeps equality locale-independent and lets a SwiftUI
/// `ForEach` over a rule set work without ceremony.
public struct ValidationFailure: Sendable, Identifiable {

    /// A stable identifier for the broken rule, e.g. `"min_length"`.
    ///
    /// Treat this as an API constant: presentation code and tests match on it,
    /// so changing a code is a breaking change. It is also the override point —
    /// an app can ignore ``message`` and switch on `code` to supply its own copy.
    public let code: String

    /// A localized, ready-to-display description of the failure.
    ///
    /// Built-in rules resolve this against the module's `Validation` string
    /// catalog; app-defined rules (``Predicate``, ``AnyOf``, ``Regex``) supply
    /// their own resource pointing at the app bundle.
    public let message: LocalizedStringResource

    public var id: String { code }

    /// Creates a failure.
    ///
    /// - Parameters:
    ///   - code: A stable identifier for the broken rule.
    ///   - message: A localized description to display.
    public init(code: String, message: LocalizedStringResource) {
        self.code = code
        self.message = message
    }
}

extension ValidationFailure: Hashable {

    /// Identity is the ``code`` only — the resolved message is a presentation
    /// detail and must not affect equality (it varies by locale).
    public static func == (lhs: ValidationFailure, rhs: ValidationFailure) -> Bool {
        lhs.code == rhs.code
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(code)
    }
}
