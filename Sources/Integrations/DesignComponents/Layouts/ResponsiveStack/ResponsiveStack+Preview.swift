//
//  ResponsiveStack+Preview.swift
//  DesignComponents
//

#if DEBUG && !os(watchOS)
import SwiftUI
import DesignFoundation

private struct ResponsiveStackPreview: View {

    @State private var width: CGFloat = 500

    var body: some View {
        VStack(spacing: 16) {
            Text("Container width: \(Int(width)) pt")
                .font(.footnote.monospaced())
                .foregroundStyle(.secondary)

            Slider(value: $width, in: 150...700)

            // No breakpoint: the stack flips to a column on its own the moment
            // the three swatches no longer fit the container width.
            ResponsiveStack(spacing: 12) {
                swatch("Leading", .blue)
                swatch("Middle", .green)
           
                swatch("Middle", .green)
                swatch("Middle", .green)
//                swatch("Trailing", .orange)
            }
//            .frame(width: width)
            .animation(.snappy, value: width)

            Spacer()
        }
        .padding()
    }

    private func swatch(_ title: String, _ color: Color) -> some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(.white)
            .padding()
            .padding(.horizontal, 30)
            .background(color)
    }
}

#Preview {
    ResponsiveStackPreview()
}
#endif
