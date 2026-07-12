import SwiftUI

/// The kind of modal presentation to apply to a route.
///
/// Each style maps to a first-class SwiftUI presentation modifier
/// (`.sheet`, `.fullScreenCover`, `.popover`). Only one route can be
/// presented per style at any given time within a ``RouterHost``.
public enum ModalStyle: Sendable, Hashable {

    /// Presents the destination as a bottom sheet.
    ///
    /// - Parameters:
    ///   - detents: Height detents (defaults to `.large`).
    ///   - dragIndicator: Visibility of the drag indicator.
    ///   - interactiveDismissDisabled: When `true`, the sheet cannot be dismissed by user gesture.
    case sheet(
        detents: Set<PresentationDetent> = [.large],
        dragIndicator: Visibility = .automatic,
        interactiveDismissDisabled: Bool = false
    )

    /// Presents the destination as a fullscreen cover.
    case fullScreenCover

    /// Presents the destination as a popover anchored to the source view.
    ///
    /// - Parameter arrowEdge: Preferred arrow direction (iPad/macOS).
    case popover(arrowEdge: Edge = .top)

    /// The style key used to compare presentation slots.
    ///
    /// The router keeps one active presentation per style; the associated
    /// configuration (detents, arrow edge, ...) is intentionally excluded
    /// from equality so that a re-present with different configuration
    /// still targets the same slot.
    public var slot: Slot {
        switch self {
        case .sheet: .sheet
        case .fullScreenCover: .fullScreenCover
        case .popover: .popover
        }
    }

    /// The set of presentation slots managed by the router.
    public enum Slot: String, Sendable, Hashable, CaseIterable {
        case sheet
        case fullScreenCover
        case popover
    }
}
