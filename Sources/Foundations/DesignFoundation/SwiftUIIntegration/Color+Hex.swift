import SwiftUI

public extension Color {
    /// Creates a `Color` from a hex string.
    ///
    /// Supported formats (with or without leading `#`):
    /// - `RGB`      — `#F0A`
    /// - `RGBA`     — `#F0A8`
    /// - `RRGGBB`   — `#FF00AA`
    /// - `RRGGBBAA` — `#FF00AA80`
    ///
    /// Returns `nil` when the input is not a valid hex color literal.
    init?(hex: String) {
        let trimmed = hex
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
            .uppercased()

        var value: UInt64 = 0
        guard Scanner(string: trimmed).scanHexInt64(&value) else { return nil }

        let r, g, b, a: Double
        switch trimmed.count {
        case 3:
            r = Double((value & 0xF00) >> 8) / 15.0
            g = Double((value & 0x0F0) >> 4) / 15.0
            b = Double(value & 0x00F) / 15.0
            a = 1.0
        case 4:
            r = Double((value & 0xF000) >> 12) / 15.0
            g = Double((value & 0x0F00) >> 8) / 15.0
            b = Double((value & 0x00F0) >> 4) / 15.0
            a = Double(value & 0x000F) / 15.0
        case 6:
            r = Double((value & 0xFF0000) >> 16) / 255.0
            g = Double((value & 0x00FF00) >> 8) / 255.0
            b = Double(value & 0x0000FF) / 255.0
            a = 1.0
        case 8:
            r = Double((value & 0xFF000000) >> 24) / 255.0
            g = Double((value & 0x00FF0000) >> 16) / 255.0
            b = Double((value & 0x0000FF00) >> 8) / 255.0
            a = Double(value & 0x000000FF) / 255.0
        default:
            return nil
        }

        self = Color(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}
