//
//  Marquee+Preview.swift
//  DesignComponents
//

#if DEBUG && !os(watchOS)
import SwiftUI
import DesignFoundation

private struct MarqueePreview: View {

    @State private var velocity: CGFloat = 40

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Velocity: \(Int(velocity)) pt/s")
                .font(.footnote.monospaced())
                .foregroundStyle(.secondary)

            Slider(value: $velocity, in: 10...160)

            // A long line: rolls continuously, wrapping seamlessly.
            Marquee(velocity: velocity) {
                Text("Breaking — this headline just keeps on rolling, forever and ever …")
                    .font(.largeTitle)
                    .padding(8)
            }
            
            .background(.quaternary, in: .rect(cornerRadius: 12))

            // Even a short line still scrolls — it's an infinite ticker.
            Marquee(velocity: velocity) {
                Label("Now playing", systemImage: "music.note")
                    .font(.headline)
                    
            }

            .padding(8)
            .background(.quaternary, in: .rect(cornerRadius: 12))

            Spacer()
        }
        .padding()
    }
}

#Preview {
    MarqueePreview()
}
#endif
