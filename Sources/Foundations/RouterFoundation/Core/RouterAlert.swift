import SwiftUI

/// A declarative, value-typed alert descriptor.
///
/// Alerts are modeled as data so they can be dispatched through the
/// middleware pipeline, deep-linked, and unit-tested without spinning
/// up a SwiftUI hierarchy.
public struct RouterAlert: Identifiable, Sendable, Hashable {

    public let id: UUID
    public let title: LocalizedStringResource
    public let message: LocalizedStringResource?
    public let actions: [Action]

    public init(
        id: UUID = UUID(),
        title: LocalizedStringResource,
        message: LocalizedStringResource? = nil,
        actions: [Action] = [.default(title: "OK")]
    ) {
        self.id = id
        self.title = title
        self.message = message
        self.actions = actions
    }

    /// A single alert button.
    public struct Action: Sendable, Hashable {

        public let id: UUID
        public let title: LocalizedStringResource
        public let role: ButtonRole?
        public let handler: @MainActor @Sendable () -> Void

        public init(
            id: UUID = UUID(),
            title: LocalizedStringResource,
            role: ButtonRole? = nil,
            handler: @MainActor @Sendable @escaping () -> Void = {}
        ) {
            self.id = id
            self.title = title
            self.role = role
            self.handler = handler
        }

        public static func == (lhs: Action, rhs: Action) -> Bool {
            lhs.id == rhs.id
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(id)
        }

        // MARK: Convenience builders

        public static func `default`(
            title: LocalizedStringResource,
            handler: @MainActor @Sendable @escaping () -> Void = {}
        ) -> Action {
            Action(title: title, role: nil, handler: handler)
        }

        public static func cancel(
            title: LocalizedStringResource = "Cancel",
            handler: @MainActor @Sendable @escaping () -> Void = {}
        ) -> Action {
            Action(title: title, role: .cancel, handler: handler)
        }

        public static func destructive(
            title: LocalizedStringResource,
            handler: @MainActor @Sendable @escaping () -> Void = {}
        ) -> Action {
            Action(title: title, role: .destructive, handler: handler)
        }
    }

    public static func == (lhs: RouterAlert, rhs: RouterAlert) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

/// A confirmation dialog descriptor. Structurally identical to ``RouterAlert``
/// but rendered through `.confirmationDialog`. Kept as a distinct type so
/// the router state exposes clear intent at the type level.
public struct RouterConfirmationDialog: Identifiable, Sendable, Hashable {

    public let id: UUID
    public let title: LocalizedStringResource
    public let message: LocalizedStringResource?
    public let titleVisibility: Visibility
    public let actions: [RouterAlert.Action]

    public init(
        id: UUID = UUID(),
        title: LocalizedStringResource,
        message: LocalizedStringResource? = nil,
        titleVisibility: Visibility = .automatic,
        actions: [RouterAlert.Action]
    ) {
        self.id = id
        self.title = title
        self.message = message
        self.titleVisibility = titleVisibility
        self.actions = actions
    }

    public static func == (lhs: RouterConfirmationDialog, rhs: RouterConfirmationDialog) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
