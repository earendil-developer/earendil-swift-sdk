import Foundation

public extension ColorToken {
    /// The WCAG 2.1 relative luminance of this color (0 = black, 1 = white),
    /// computed from the token's hex string.
    ///
    /// Alpha is ignored — contrast is only meaningful between fully opaque
    /// fills, so a translucent token is treated as its solid color.
    var relativeLuminance: Double {
        guard let (r, g, b) = ColorToken.rgb(fromHex: hex) else { return 0 }
        func linear(_ channel: Double) -> Double {
            channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    /// The WCAG 2.1 contrast ratio between this token and another, from `1`
    /// (identical) to `21` (black on white). Order-independent.
    ///
    /// Rule-of-thumb thresholds (WCAG AA): `4.5` for normal text, `3.0` for
    /// large text and UI component boundaries.
    func contrastRatio(against other: ColorToken) -> Double {
        let l1 = relativeLuminance
        let l2 = other.relativeLuminance
        let lighter = max(l1, l2)
        let darker = min(l1, l2)
        return (lighter + 0.05) / (darker + 0.05)
    }

    /// Parses a hex string into linear-space-free sRGB channels in `0...1`.
    /// Supports the same shorthand forms as ``SwiftUI/Color/init(hex:)``.
    private static func rgb(fromHex hex: String) -> (Double, Double, Double)? {
        let trimmed = hex
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
            .uppercased()

        var value: UInt64 = 0
        guard Scanner(string: trimmed).scanHexInt64(&value) else { return nil }

        switch trimmed.count {
        case 3:
            return (Double((value & 0xF00) >> 8) / 15.0,
                    Double((value & 0x0F0) >> 4) / 15.0,
                    Double(value & 0x00F) / 15.0)
        case 4:
            return (Double((value & 0xF000) >> 12) / 15.0,
                    Double((value & 0x0F00) >> 8) / 15.0,
                    Double((value & 0x00F0) >> 4) / 15.0)
        case 6:
            return (Double((value & 0xFF0000) >> 16) / 255.0,
                    Double((value & 0x00FF00) >> 8) / 255.0,
                    Double(value & 0x0000FF) / 255.0)
        case 8:
            return (Double((value & 0xFF000000) >> 24) / 255.0,
                    Double((value & 0x00FF0000) >> 16) / 255.0,
                    Double((value & 0x0000FF00) >> 8) / 255.0)
        default:
            return nil
        }
    }
}
