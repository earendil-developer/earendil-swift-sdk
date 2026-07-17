//
//  Drawer+Preview.swift
//  DesignComponents
//

#if canImport(UIKit) && !os(watchOS) && DEBUG
import SwiftUI
import DesignFoundation

private struct DrawerPreview: View {
    @State private var isOpen = false
    @State private var edge: Edge = .leading
    @State private var coordination: DrawerGestureCoordination = .yieldToScrollView

    @Environment(\.designTheme) private var theme

    var body: some View {
        // `.drawer` returns a `Drawer`, so the coordination modifier chains.
        mainContent
            .drawer(edge, isPresented: $isOpen) { panel }
            .drawerGestureCoordination(coordination)
            .drawerGlass(.regular)
            .drawerElevation(theme.elevation.lg)
    }

    // MARK: Main content — controls + a scroll view along the drawer's axis

    private var mainContent: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            VStack(spacing: 16) {
                controls
                Divider()
                Text(hint)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                scrollDemo
                ProgressSample()
            }
            .padding(.top)
        }
        .background(.tertiary)
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Picker("Edge", selection: $edge) {
                Text("Leading").tag(Edge.leading)
                Text("Trailing").tag(Edge.trailing)
                Text("Top").tag(Edge.top)
                Text("Bottom").tag(Edge.bottom)
            }
            .pickerStyle(.segmented)

            Picker("Coordination", selection: $coordination) {
                Text("Yield to ScrollView").tag(DrawerGestureCoordination.yieldToScrollView)
                Text("Standalone").tag(DrawerGestureCoordination.standalone)
            }
            .pickerStyle(.segmented)

            Button("Open drawer") { isOpen = true }
                .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal)
    }

    private var hint: String {
        switch coordination {
        case .yieldToScrollView:
            "Scroll away from the \(edgeName) edge, then swipe: the ScrollView wins. Scroll back to the edge, then swipe: the drawer opens."
        case .standalone:
            "The drawer gesture always wins — the ScrollView never gets the swipe toward the \(edgeName) edge."
        }
    }

    private var edgeName: String {
        switch edge {
        case .leading: "leading"
        case .trailing: "trailing"
        case .top: "top"
        case .bottom: "bottom"
        }
    }

    // MARK: Scroll view matching the drawer's axis

    @ViewBuilder
    private var scrollDemo: some View {
        switch edge.drawerAxis {
        case .horizontal:
            ScrollView(.horizontal) {
                LazyHStack(spacing: 12) {
                    ForEach(0..<20, id: \.self) { index in
                        tile(index).frame(width: 120, height: 160)
                    }
                }
                .padding(.horizontal)
            }
        case .vertical:
            ScrollView(.vertical) {
                LazyVStack(spacing: 12) {
                    ForEach(0..<30, id: \.self) { index in
                        tile(index).frame(maxWidth: .infinity, minHeight: 64)
                    }
                }
                .padding(.horizontal)
            }
        }
    }

    private func tile(_ index: Int) -> some View {
        let palette: [Color] = [.blue, .green, .orange, .pink, .purple, .teal]
        return RoundedRectangle(cornerRadius: 12)
            .fill(palette[index % palette.count].gradient)
            .overlay(Text("\(index + 1)").font(.headline).foregroundStyle(.white))
    }

    // MARK: Drawer panel

    private var panel: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Drawer").font(.title2)
            Button("Item 1") {}
            Button("Item 2") {}
            Button("Close") { isOpen = false }
            Spacer()
        }
        .padding()
    }
}

/// Demonstrates consumption of ``EnvironmentValues/drawerProgress``.
private struct ProgressSample: View {
    @Environment(\.drawerProgress) private var progress

    var body: some View {
        Text("Progress: \(progress, specifier: "%.2f")")
            .monospacedDigit()
            .foregroundStyle(.secondary)
    }
}

#Preview {
    DrawerPreview()
}
#endif
