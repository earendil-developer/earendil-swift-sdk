import CoreGraphics

/// Layout tokens: responsive breakpoints, container max widths and grid
/// spacing. Kept optional-friendly because layout constraints are less
/// meaningful on some Apple platforms (e.g. watchOS).
public struct LayoutTokens: Sendable, Hashable, DesignTokenSection {
    public struct Breakpoints: Sendable, Hashable {
        public let sm: CGFloat
        public let md: CGFloat
        public let lg: CGFloat
        public let xl: CGFloat
        public let custom: [String: CGFloat]

        public init(sm: CGFloat, md: CGFloat, lg: CGFloat, xl: CGFloat, custom: [String: CGFloat] = [:]) {
            self.sm = sm
            self.md = md
            self.lg = lg
            self.xl = xl
            self.custom = custom
        }

        public subscript(name: String) -> CGFloat? { custom[name] }

        static let knownKeys: Set<String> = ["sm", "md", "lg", "xl"]

        static func from(_ dict: [String: CGFloat], fallback: Breakpoints) -> Breakpoints {
            Breakpoints(
                sm: dict.value("sm", or: fallback.sm),
                md: dict.value("md", or: fallback.md),
                lg: dict.value("lg", or: fallback.lg),
                xl: dict.value("xl", or: fallback.xl),
                custom: dict.customKeys(excluding: knownKeys)
            )
        }
    }

    public struct Containers: Sendable, Hashable {
        public let sm: CGFloat
        public let md: CGFloat
        public let lg: CGFloat
        public let xl: CGFloat
        public let custom: [String: CGFloat]

        public init(sm: CGFloat, md: CGFloat, lg: CGFloat, xl: CGFloat, custom: [String: CGFloat] = [:]) {
            self.sm = sm
            self.md = md
            self.lg = lg
            self.xl = xl
            self.custom = custom
        }

        public subscript(name: String) -> CGFloat? { custom[name] }

        static let knownKeys: Set<String> = ["sm", "md", "lg", "xl"]

        static func from(_ dict: [String: CGFloat], fallback: Containers) -> Containers {
            Containers(
                sm: dict.value("sm", or: fallback.sm),
                md: dict.value("md", or: fallback.md),
                lg: dict.value("lg", or: fallback.lg),
                xl: dict.value("xl", or: fallback.xl),
                custom: dict.customKeys(excluding: knownKeys)
            )
        }
    }

    public let breakpoints: Breakpoints
    public let containers: Containers
    public let gridSpacing: CGFloat
    public let gridColumns: Int

    public init(breakpoints: Breakpoints, containers: Containers, gridSpacing: CGFloat, gridColumns: Int) {
        self.breakpoints = breakpoints
        self.containers = containers
        self.gridSpacing = gridSpacing
        self.gridColumns = gridColumns
    }

    // MARK: Decoding

    private enum CodingKeys: String, CodingKey {
        case breakpoints, containers, gridSpacing, gridColumns
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let d = Self.default
        let rawBreakpoints = try container.decodeIfPresent([String: CGFloat].self, forKey: .breakpoints) ?? [:]
        let rawContainers = try container.decodeIfPresent([String: CGFloat].self, forKey: .containers) ?? [:]
        self.init(
            breakpoints: Breakpoints.from(rawBreakpoints, fallback: d.breakpoints),
            containers: Containers.from(rawContainers, fallback: d.containers),
            gridSpacing: try container.decodeIfPresent(CGFloat.self, forKey: .gridSpacing) ?? d.gridSpacing,
            gridColumns: try container.decodeIfPresent(Int.self, forKey: .gridColumns) ?? d.gridColumns
        )
    }

    public static let `default` = LayoutTokens(
        breakpoints: .init(sm: 480, md: 768, lg: 1024, xl: 1280),
        containers: .init(sm: 480, md: 720, lg: 960, xl: 1200),
        gridSpacing: 16,
        gridColumns: 12
    )
}
