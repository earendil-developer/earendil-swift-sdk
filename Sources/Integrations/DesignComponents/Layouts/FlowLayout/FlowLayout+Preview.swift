//
//  FlowLayout+Preview.swift
//  DesignComponents
//

#if DEBUG && !os(watchOS)
import SwiftUI
import DesignFoundation

private struct FlowLayoutPreview: View {

    @State private var width: CGFloat = 320
    @State private var alignment: HorizontalAlignment = .leading

    private let tags = [
        "Swift", "SwiftUI", "Concurrency", "Layout", "Design Tokens",
        "Accessibility", "Previews", "Testing", "iOS", "macOS", "Flow",
    ]

    var body: some View {
        VStack(spacing: 16) {
            Text("Container width: \(Int(width)) pt")
                .font(.footnote.monospaced())
                .foregroundStyle(.secondary)

            Slider(value: $width, in: 150...500)

            Picker("Alignment", selection: alignmentTag) {
                Text("Leading").tag(0)
                Text("Center").tag(1)
                Text("Trailing").tag(2)
            }
            .pickerStyle(.segmented)

            FlowLayout(spacing: 8, alignment: alignment) {
                ForEach(tags, id: \.self) { tag in
                    Text(tag)
                        .font(.subheadline)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 12)
                        .background(.tint.opacity(0.15), in: .capsule)
                        .overlay(Capsule().strokeBorder(.tint.opacity(0.4)))
                }
            }
            .frame(width: width, alignment: .leading)
            .animation(.snappy, value: width)
            .border(.quaternary)

            Spacer()
        }
        .padding()
    }

    /// Bridges the segmented control's `Int` tag to `HorizontalAlignment`.
    private var alignmentTag: Binding<Int> {
        Binding(
            get: {
                switch alignment {
                case .center: 1
                case .trailing: 2
                default: 0
                }
            },
            set: { alignment = [.leading, .center, .trailing][$0] }
        )
    }
}

#Preview {
    FlowLayoutPreview()
}
#endif
