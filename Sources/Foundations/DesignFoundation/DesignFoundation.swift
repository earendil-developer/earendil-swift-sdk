/// # DesignFoundation
///
/// A client-agnostic foundation library for building SwiftUI design systems.
///
/// `DesignFoundation` exposes strongly-typed, JSON-driven design tokens
/// (colors, typography, spacing, radii, elevation, borders, motion, icons,
/// layout and z-index) and injects them into the SwiftUI environment as a
/// single ``DesignTheme``. Client apps consume this package and build their
/// own atoms (buttons, inputs, cards…) on top of it.
///
/// ## Quickstart
///
/// ```swift
/// import SwiftUI
/// import DesignFoundation
///
/// @main
/// struct MyApp: App {
///     @Environment(\.colorScheme) private var colorScheme
///     private let themes: DesignThemeCollection
///
///     init() {
///         let url = Bundle.main.url(forResource: "AppTheme", withExtension: "json")!
///         self.themes = try! ThemeParser().parse(url: url)
///     }
///
///     var body: some Scene {
///         WindowGroup {
///             ContentView()
///                 .designTheme(themes.theme(for: colorScheme))
///         }
///     }
/// }
/// ```
///
/// ## Reading tokens inside a view
///
/// ```swift
/// struct Greeting: View {
///     @Environment(\.designTheme) private var theme
///
///     var body: some View {
///         Text("Hello")
///             .font(theme.typography.body.medium.font)
///             .foregroundStyle(theme.colors.text.primary.color)
///             .padding(theme.spacing.md)
///             .background(theme.colors.surface.primary.color)
///             .clipShape(RoundedRectangle(cornerRadius: theme.radii.md))
///     }
/// }
/// ```
public enum DesignFoundation {
    /// The current DesignFoundation package version.
    public static let version = "1.0.0"
}
