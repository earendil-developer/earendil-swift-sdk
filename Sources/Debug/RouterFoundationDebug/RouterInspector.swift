import SwiftUI
import RouterFoundation

/// A live inspector for a ``Router``: its navigation stack, modal slots, and
/// pending alert / confirmation dialog, plus buttons to drive it. Because
/// `Router` is `@Observable`, the inspector updates as navigation happens.
///
/// Navigation bugs are opaque from the outside — this makes the router's
/// entire state visible and pokeable. Actions go through `Router.send(_:)`
/// (fire-and-forget), so buttons stay synchronous and non-throwing.
///
/// Pushing needs concrete `Route` values, which can't be synthesised
/// generically — pass `sampleRoutes` to get a "Push" button per route.
///
/// Ships in the standalone `RouterFoundationDebug` product so it links only
/// in Debug configurations of a client app.
///
/// ```swift
/// content.routerInspectorSheet(
///     isPresented: $showsRouter,
///     router: router,
///     sampleRoutes: [.home, .settings, .profile(userID: "42")]
/// )
/// ```
public struct RouterInspector<Route: RouteRepresentable>: View {

    @Environment(\.dismiss) private var dismiss

    private let router: Router<Route>
    private let sampleRoutes: [Route]

    public init(router: Router<Route>, sampleRoutes: [Route] = []) {
        self.router = router
        self.sampleRoutes = sampleRoutes
    }

    public var body: some View {
        NavigationStack {
            List {
                stackSection
                modalsSection
                overlaysSection
                if !sampleRoutes.isEmpty { pushSection }
                actionsSection
            }
            .navigationTitle("Router")
            #if os(iOS) || os(visionOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    // MARK: - Stack

    private var stackSection: some View {
        Section("Stack (\(router.stack.count))") {
            if router.stack.isEmpty {
                Text("empty — at root").foregroundStyle(.secondary).font(.footnote)
            } else {
                ForEach(Array(router.stack.enumerated()), id: \.offset) { index, route in
                    HStack {
                        Text("\(index)").font(.footnote.monospaced()).foregroundStyle(.secondary)
                        Text(String(describing: route)).font(.footnote.monospaced()).lineLimit(2)
                        Spacer()
                        if index < router.stack.count - 1 {
                            Button("pop to") {
                                router.send(.pop(count: router.stack.count - 1 - index))
                            }
                            .buttonStyle(.borderless)
                            .font(.caption)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Modals

    private var modalsSection: some View {
        Section("Modals") {
            modalRow("Sheet", slot: .sheet, presented: router.sheet)
            modalRow("Full-screen cover", slot: .fullScreenCover, presented: router.fullScreenCover)
            modalRow("Popover", slot: .popover, presented: router.popover)
        }
    }

    private func modalRow(_ title: String, slot: ModalStyle.Slot, presented: PresentedRoute<Route>?) -> some View {
        HStack {
            Text(title).font(.footnote)
            Spacer()
            if let presented {
                Text(String(describing: presented.route))
                    .font(.footnote.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Button("dismiss") { router.send(.dismiss(slot)) }
                    .buttonStyle(.borderless)
                    .font(.caption)
            } else {
                Text("—").foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: - Overlays

    private var overlaysSection: some View {
        Section("Overlays") {
            HStack {
                Text("Alert").font(.footnote)
                Spacer()
                if let alert = router.alert {
                    Text(alert.title).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                } else {
                    Text("—").foregroundStyle(.tertiary)
                }
            }
            HStack {
                Text("Confirmation dialog").font(.footnote)
                Spacer()
                if let dialog = router.confirmationDialog {
                    Text(dialog.title).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                } else {
                    Text("—").foregroundStyle(.tertiary)
                }
            }
        }
    }

    // MARK: - Push

    private var pushSection: some View {
        Section("Push a sample route") {
            ForEach(sampleRoutes, id: \.self) { route in
                Button {
                    router.send(.push(route))
                } label: {
                    Label(String(describing: route), systemImage: "plus.circle")
                        .font(.footnote.monospaced())
                }
            }
        }
    }

    // MARK: - Actions

    private var actionsSection: some View {
        Section("Actions") {
            Button("Pop") { router.send(.pop(count: 1)) }
                .disabled(router.stack.isEmpty)
            Button("Pop to root") { router.send(.popToRoot) }
                .disabled(router.stack.isEmpty)
            Button("Dismiss all modals & overlays", role: .destructive) {
                router.send(.dismissAll)
            }
        }
        .font(.footnote)
    }
}

// MARK: - Sheet modifier

public extension View {
    /// Presents the debug ``RouterInspector`` as a modal sheet. Available
    /// only in Debug builds.
    func routerInspectorSheet<Route: RouteRepresentable>(
        isPresented: Binding<Bool>,
        router: Router<Route>,
        sampleRoutes: [Route] = []
    ) -> some View {
        sheet(isPresented: isPresented) {
            RouterInspector(router: router, sampleRoutes: sampleRoutes)
        }
    }
}
