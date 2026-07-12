import CoreGraphics

/// The base spacing scale used across a theme. Values are expressed as
/// SwiftUI-native `CGFloat` points.
public struct SpacingTokens: Sendable, Hashable, DesignTokenSection {
    public let none: CGFloat
    public let xxs: CGFloat
    public let xs: CGFloat
    public let sm: CGFloat
    public let md: CGFloat
    public let lg: CGFloat
    public let xl: CGFloat
    public let xxl: CGFloat
    public let custom: [String: CGFloat]

    public init(
        none: CGFloat,
        xxs: CGFloat,
        xs: CGFloat,
        sm: CGFloat,
        md: CGFloat,
        lg: CGFloat,
        xl: CGFloat,
        xxl: CGFloat,
        custom: [String: CGFloat] = [:]
    ) {
        self.none = none
        self.xxs = xxs
        self.xs = xs
        self.sm = sm
        self.md = md
        self.lg = lg
        self.xl = xl
        self.xxl = xxl
        self.custom = custom
    }

    /// Look up a custom spacing value by name (e.g. `"xxxl"`).
    public subscript(name: String) -> CGFloat? { custom[name] }

    // MARK: Decoding

    private static let knownKeys: Set<String> = ["none", "xxs", "xs", "sm", "md", "lg", "xl", "xxl"]

    public init(from decoder: Decoder) throws {
        let dict = try [String: CGFloat](from: decoder)
        let d = Self.default
        self.init(
            none: dict.value("none", or: d.none),
            xxs:  dict.value("xxs",  or: d.xxs),
            xs:   dict.value("xs",   or: d.xs),
            sm:   dict.value("sm",   or: d.sm),
            md:   dict.value("md",   or: d.md),
            lg:   dict.value("lg",   or: d.lg),
            xl:   dict.value("xl",   or: d.xl),
            xxl:  dict.value("xxl",  or: d.xxl),
            custom: dict.customKeys(excluding: Self.knownKeys)
        )
    }

    public static let `default` = SpacingTokens(
        none: 0, xxs: 2, xs: 4, sm: 8, md: 16, lg: 24, xl: 32, xxl: 48
    )
}
