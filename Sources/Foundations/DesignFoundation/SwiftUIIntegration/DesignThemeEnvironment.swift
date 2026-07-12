import SwiftUI

public extension EnvironmentValues {
    /// The current design theme available in the SwiftUI environment. Defaults
    /// to ``DesignTheme/fallback`` when no theme has been injected — this makes
    /// previews and unit-test hosts render without crashing.
    @Entry var designTheme: DesignTheme = .fallback
}

public extension View {
    /// Inject a ``DesignTheme`` into the SwiftUI environment for this view and
    /// its descendants.
    ///
    /// ```swift
    /// ContentView()
    ///     .designTheme(collection.theme(for: colorScheme))
    /// ```
    func designTheme(_ theme: DesignTheme) -> some View {
        environment(\.designTheme, theme)
    }
}
