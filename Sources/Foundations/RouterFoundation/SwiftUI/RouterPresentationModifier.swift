import SwiftUI

/// Attaches every modal / alert / confirmation-dialog binding managed by a
/// ``Router`` to the wrapped view. Applied by ``RouterHost`` — apps rarely
/// need to use this directly, but it is public to enable custom container
/// integrations (e.g. wrapping a `TabView` where each tab has its own
/// router but the modals should live on the parent).
public struct RouterPresentationModifier<Route: RouteRepresentable, Destination: View>: ViewModifier {

    @Bindable private var router: Router<Route>
    private let destination: (Route) -> Destination

    public init(router: Router<Route>, @ViewBuilder destination: @escaping (Route) -> Destination) {
        self._router = Bindable(router)
        self.destination = destination
    }

    public func body(content: Content) -> some View {
        content
            .sheet(item: $router.sheet) { presented in
                destination(presented.route)
                    .modifier(SheetStyleModifier(style: presented.style))
            }
            .modifier(FullScreenCoverPresentationModifier(router: router, destination: destination))
            .modifier(PopoverPresentationModifier(router: router, destination: destination))
            .modifier(AlertPresentationModifier(router: router))
            .modifier(ConfirmationDialogPresentationModifier(router: router))
    }
}

// MARK: - Fullscreen cover bridge (iOS/tvOS/watchOS/visionOS only)

private struct FullScreenCoverPresentationModifier<Route: RouteRepresentable, Destination: View>: ViewModifier {

    @Bindable var router: Router<Route>
    let destination: (Route) -> Destination

    func body(content: Content) -> some View {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        content.fullScreenCover(item: $router.fullScreenCover) { presented in
            destination(presented.route)
        }
        #else
        content
        #endif
    }
}

// MARK: - Popover bridge (iOS/macOS/visionOS only)

private struct PopoverPresentationModifier<Route: RouteRepresentable, Destination: View>: ViewModifier {

    @Bindable var router: Router<Route>
    let destination: (Route) -> Destination

    func body(content: Content) -> some View {
        #if os(iOS) || os(macOS) || os(visionOS)
        content.popover(
            item: $router.popover,
            attachmentAnchor: .rect(.bounds),
            arrowEdge: popoverArrowEdge
        ) { presented in
            destination(presented.route)
        }
        #else
        content
        #endif
    }

    private var popoverArrowEdge: Edge? {
        if case .popover(let arrowEdge) = router.popover?.style {
            return arrowEdge
        }
        return nil
    }
}

// MARK: - Sheet configuration

private struct SheetStyleModifier: ViewModifier {

    let style: ModalStyle

    func body(content: Content) -> some View {
        if case .sheet(let detents, let dragIndicator, let interactiveDismissDisabled) = style {
            content
                .presentationDetents(detents)
                .presentationDragIndicator(dragIndicator)
                .interactiveDismissDisabled(interactiveDismissDisabled)
        } else {
            content
        }
    }
}

// MARK: - Alert bridge

private struct AlertPresentationModifier<Route: RouteRepresentable>: ViewModifier {

    @Bindable var router: Router<Route>

    func body(content: Content) -> some View {
        content.alert(
            router.alert.map { Text($0.title) } ?? Text(verbatim: ""),
            isPresented: Binding(
                get: { router.alert != nil },
                set: { if !$0 { router.alert = nil } }
            ),
            presenting: router.alert,
            actions: { alert in
                ForEach(alert.actions, id: \.id) { action in
                    Button(role: action.role) {
                        action.handler()
                    } label: {
                        Text(action.title)
                    }
                }
            },
            message: { alert in
                if let message = alert.message {
                    Text(message)
                }
            }
        )
    }
}

// MARK: - Confirmation dialog bridge

private struct ConfirmationDialogPresentationModifier<Route: RouteRepresentable>: ViewModifier {

    @Bindable var router: Router<Route>

    func body(content: Content) -> some View {
        content.confirmationDialog(
            router.confirmationDialog.map { Text($0.title) } ?? Text(verbatim: ""),
            isPresented: Binding(
                get: { router.confirmationDialog != nil },
                set: { if !$0 { router.confirmationDialog = nil } }
            ),
            titleVisibility: router.confirmationDialog?.titleVisibility ?? .automatic,
            presenting: router.confirmationDialog,
            actions: { dialog in
                ForEach(dialog.actions, id: \.id) { action in
                    Button(role: action.role) {
                        action.handler()
                    } label: {
                        Text(action.title)
                    }
                }
            },
            message: { dialog in
                if let message = dialog.message {
                    Text(message)
                }
            }
        )
    }
}
