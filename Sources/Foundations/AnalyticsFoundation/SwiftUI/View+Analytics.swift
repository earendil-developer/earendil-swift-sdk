import SwiftUI

// MARK: - Environment injection

public extension EnvironmentValues {

    /// The tracker used by ``trackScreen(_:properties:)`` and available to
    /// any view via `@Environment(\.analyticsTracker)`.
    @Entry var analyticsTracker: any AnalyticsTracker = NoOpAnalyticsTracker()
}

public extension View {

    /// Inject a tracker into the environment for descendants.
    ///
    /// Place at the root of the view hierarchy, typically in the app's
    /// top-level scene:
    ///
    /// ```swift
    /// WindowGroup { AppRootView() }
    ///     .analyticsTracker(CompositeAnalyticsTracker([mixpanel, firebase]))
    /// ```
    func analyticsTracker(_ tracker: any AnalyticsTracker) -> some View {
        environment(\.analyticsTracker, tracker)
    }

    /// Fire a `screen` call on the environment tracker when this view
    /// appears. The call is dispatched once per `onAppear` — SwiftUI may
    /// re-invoke `onAppear` on view identity changes, which matches the
    /// intended semantics for most analytics providers.
    func trackScreen(
        _ name: String,
        properties: AnalyticsProperties = [:]
    ) -> some View {
        modifier(TrackScreenModifier(name: name, properties: properties))
    }
}

// MARK: - Screen tracking modifier

private struct TrackScreenModifier: ViewModifier {

    let name: String
    let properties: AnalyticsProperties

    @Environment(\.analyticsTracker) private var tracker

    func body(content: Content) -> some View {
        content.onAppear {
            let tracker = tracker
            let name = name
            let properties = properties
            Task {
                await tracker.screen(name, properties: properties)
            }
        }
    }
}
