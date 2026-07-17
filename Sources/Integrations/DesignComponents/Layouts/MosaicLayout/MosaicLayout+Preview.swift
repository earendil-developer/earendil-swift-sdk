//
//  MosaicLayout+Preview.swift
//  DesignComponents
//

#if DEBUG && !os(watchOS)
import SwiftUI
import DesignFoundation

private struct MosaicLayoutPreview: View {

    @State private var columns = 3

    // Deterministic pseudo-random heights so the mosaic looks uneven.
    private let tiles: [(color: Color, height: CGFloat)] = (0..<14).map { index in
        let palette: [Color] = [.blue, .green, .orange, .pink, .purple, .teal]
        let heights: [CGFloat] = [60, 120, 90, 150, 80, 110, 140, 70]
        return (palette[index % palette.count], heights[index % heights.count])
    }

    var body: some View {
        VStack(spacing: 16) {
            Stepper("Columns: \(columns)", value: $columns, in: 1...5)

            ScrollView {
                MosaicLayout(columns: columns, spacing: 8) {
                    ForEach(Array(tiles.enumerated()), id: \.offset) { index, tile in
                        RoundedRectangle(cornerRadius: 12)
                            .fill(tile.color.gradient)
                            .frame(height: tile.height)
                            .overlay(Text("\(index + 1)").font(.headline).foregroundStyle(.white))
                    }
                }
                .animation(.snappy, value: columns)
            }
        }
        .padding()
    }
}

#Preview {
    MosaicLayoutPreview()
}
#endif
