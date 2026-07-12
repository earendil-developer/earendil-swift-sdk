import CoreGraphics

/// The corner-radius scale used across a theme. The `full` value should be
/// treated as "fully rounded" (i.e. large enough to always produce a pill or
/// circle). By convention it is stored as a large number such as `9999`.
public struct RadiusTokens: Sendable, Hashable, DesignTokenSection {
    public let none: CGFloat
    public let sm: CGFloat
    public let md: CGFloat
    public let lg: CGFloat
    public let xl: CGFloat
    public let full: CGFloat
    public let custom: [String: CGFloat]

    public init(
        none: CGFloat,
        sm: CGFloat,
        md: CGFloat,
        lg: CGFloat,
        xl: CGFloat,
        full: CGFloat,
        custom: [String: CGFloat] = [:]
    ) {
        self.none = none
        self.sm = sm
        self.md = md
        self.lg = lg
        self.xl = xl
        self.full = full
        self.custom = custom
    }

    public subscript(name: String) -> CGFloat? { custom[name] }

    // MARK: Decoding

    private static let knownKeys: Set<String> = ["none", "sm", "md", "lg", "xl", "full"]

    public init(from decoder: Decoder) throws {
        let dict = try [String: CGFloat](from: decoder)
        let d = Self.default
        self.init(
            none: dict.value("none", or: d.none),
            sm:   dict.value("sm",   or: d.sm),
            md:   dict.value("md",   or: d.md),
            lg:   dict.value("lg",   or: d.lg),
            xl:   dict.value("xl",   or: d.xl),
            full: dict.value("full", or: d.full),
            custom: dict.customKeys(excluding: Self.knownKeys)
        )
    }

    public static let `default` = RadiusTokens(
        none: 0, sm: 4, md: 8, lg: 12, xl: 20, full: 9999
    )
}
