import Foundation

/// The exhaustive set of navigation intents a router can dispatch.
///
/// All state mutations flow through actions so they can be intercepted by
/// middlewares (auth guards, analytics, feature flags). Actions are pure
/// values — dispatching them does not perform navigation directly; the
/// router applies them once the middleware pipeline resolves.
public enum RouterAction<Route: RouteRepresentable>: Sendable, Hashable {

    // MARK: - Stack

    /// Push a route onto the top of the navigation stack.
    case push(Route)

    /// Pop the top `count` routes from the stack (clamped to stack size).
    case pop(count: Int)

    /// Pop until the stack is empty.
    case popToRoot

    /// Pop back to the given route (inclusive of subsequent routes).
    /// No-op if the route is not on the stack.
    case popTo(Route)

    /// Replace the entire navigation stack.
    case setStack([Route])

    /// Replace the top of the stack with the given route.
    /// Equivalent to `pop` + `push` performed atomically.
    case replaceTop(Route)

    // MARK: - Modal

    /// Present a route modally with the given style.
    case present(Route, style: ModalStyle)

    /// Dismiss the current presentation for the given slot.
    case dismiss(ModalStyle.Slot)

    /// Dismiss every active modal presentation.
    case dismissAll

    // MARK: - Alerts

    /// Show an alert.
    case showAlert(RouterAlert)

    /// Show a confirmation dialog.
    case showConfirmationDialog(RouterConfirmationDialog)

    // MARK: - Batch

    /// Dispatch a sequence of actions atomically (useful for deep links).
    indirect case batch([RouterAction<Route>])

    // MARK: - Diagnostics

    /// A short human-readable label for logging.
    public var diagnosticLabel: String {
        switch self {
        case .push: "push"
        case .pop: "pop"
        case .popToRoot: "popToRoot"
        case .popTo: "popTo"
        case .setStack: "setStack"
        case .replaceTop: "replaceTop"
        case .present: "present"
        case .dismiss: "dismiss"
        case .dismissAll: "dismissAll"
        case .showAlert: "showAlert"
        case .showConfirmationDialog: "showConfirmationDialog"
        case .batch: "batch"
        }
    }
}
