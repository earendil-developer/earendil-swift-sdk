import CoreGraphics

/// Icon tokens: a size scale and an optional alias → concrete-name mapping so
/// clients can address icons semantically (`"chevronRight"`) rather than
/// referencing an SF Symbol or asset name directly.
public struct IconTokens: Sendable, Hashable, DesignTokenSection {
    public struct Sizes: Sendable, Hashable {
        public let xs: CGFloat
        public let sm: CGFloat
        public let md: CGFloat
        public let lg: CGFloat
        public let xl: CGFloat
        public let custom: [String: CGFloat]

        public init(xs: CGFloat, sm: CGFloat, md: CGFloat, lg: CGFloat, xl: CGFloat, custom: [String: CGFloat] = [:]) {
            self.xs = xs
            self.sm = sm
            self.md = md
            self.lg = lg
            self.xl = xl
            self.custom = custom
        }

        public subscript(name: String) -> CGFloat? { custom[name] }

        static let knownKeys: Set<String> = ["xs", "sm", "md", "lg", "xl"]

        /// Build from a flat `[name: size]` dict, filling gaps from `fallback`.
        static func from(_ dict: [String: CGFloat], fallback: Sizes) -> Sizes {
            Sizes(
                xs: dict.value("xs", or: fallback.xs),
                sm: dict.value("sm", or: fallback.sm),
                md: dict.value("md", or: fallback.md),
                lg: dict.value("lg", or: fallback.lg),
                xl: dict.value("xl", or: fallback.xl),
                custom: dict.customKeys(excluding: knownKeys)
            )
        }
    }

    public let sizes: Sizes
    public let mapping: [String: String]

    public init(sizes: Sizes, mapping: [String: String] = [:]) {
        self.sizes = sizes
        self.mapping = mapping
    }

    /// Look up a concrete icon name (typically an SF Symbol) for a semantic alias.
    public func name(for alias: String) -> String? { mapping[alias] }

    // MARK: Decoding

    private enum CodingKeys: String, CodingKey {
        case sizes, mapping
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let d = Self.default
        let rawSizes = try container.decodeIfPresent([String: CGFloat].self, forKey: .sizes) ?? [:]
        self.init(
            sizes: Sizes.from(rawSizes, fallback: d.sizes),
            mapping: try container.decodeIfPresent([String: String].self, forKey: .mapping) ?? d.mapping
        )
    }

    public static let `default` = IconTokens(
        sizes: .init(xs: 12, sm: 16, md: 20, lg: 24, xl: 32),
        mapping: [:]
    )
}
