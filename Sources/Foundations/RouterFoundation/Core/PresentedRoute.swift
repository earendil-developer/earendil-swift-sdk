import Foundation

/// A concrete modal presentation carried by the router.
///
/// Wraps the underlying `Route` together with the ``ModalStyle`` it should
/// be presented with. The `id` is stable per presentation and drives
/// SwiftUI's `.sheet(item:)` / `.fullScreenCover(item:)` identity semantics
/// — re-assigning the same route with a *new* `id` will trigger a fresh
/// presentation cycle (dismiss + re-present).
public struct PresentedRoute<Route: RouteRepresentable>: Identifiable, Hashable, Sendable {

    public let id: UUID
    public let route: Route
    public let style: ModalStyle

    public init(id: UUID = UUID(), route: Route, style: ModalStyle) {
        self.id = id
        self.route = route
        self.style = style
    }
}
