import SwiftUI

public extension DesignTheme {
    /// A fallback theme used when no theme has been injected into the SwiftUI
    /// environment. Composed entirely from each token section's `.default`,
    /// so it stays in sync automatically as those baselines evolve.
    static let fallback = DesignTheme(
        id: "fallback",
        name: "Fallback",
        colorScheme: .light
    )

    /// A light preview theme built on the baseline palette. Handy for
    /// SwiftUI `#Preview` blocks.
    static let preview = DesignTheme(id: "preview", name: "Preview", colorScheme: .light)

    /// A dark preview theme using the ``ColorTokens/midnight`` palette.
    static let previewDark = DesignTheme(
        id: "preview.dark",
        name: "Preview Dark",
        colorScheme: .dark,
        colors: .midnight
    )
}
