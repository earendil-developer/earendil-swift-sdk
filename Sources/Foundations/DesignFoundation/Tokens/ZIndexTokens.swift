/// Layering scale used to keep overlays, modals, dropdowns, tooltips and
/// toasts consistently ordered across a UI. Values are `Double` so they can
/// be handed directly to SwiftUI's `zIndex(_:)` modifier.
public struct ZIndexTokens: Sendable, Hashable, DesignTokenSection {
    public let base: Double
    public let content: Double
    public let dropdown: Double
    public let sticky: Double
    public let overlay: Double
    public let modal: Double
    public let toast: Double
    public let tooltip: Double
    public let custom: [String: Double]

    public init(
        base: Double,
        content: Double,
        dropdown: Double,
        sticky: Double,
        overlay: Double,
        modal: Double,
        toast: Double,
        tooltip: Double,
        custom: [String: Double] = [:]
    ) {
        self.base = base
        self.content = content
        self.dropdown = dropdown
        self.sticky = sticky
        self.overlay = overlay
        self.modal = modal
        self.toast = toast
        self.tooltip = tooltip
        self.custom = custom
    }

    public subscript(name: String) -> Double? { custom[name] }

    // MARK: Decoding

    private static let knownKeys: Set<String> = [
        "base", "content", "dropdown", "sticky", "overlay", "modal", "toast", "tooltip"
    ]

    public init(from decoder: Decoder) throws {
        let dict = try [String: Double](from: decoder)
        let d = Self.default
        self.init(
            base:     dict.value("base",     or: d.base),
            content:  dict.value("content",  or: d.content),
            dropdown: dict.value("dropdown", or: d.dropdown),
            sticky:   dict.value("sticky",   or: d.sticky),
            overlay:  dict.value("overlay",  or: d.overlay),
            modal:    dict.value("modal",    or: d.modal),
            toast:    dict.value("toast",    or: d.toast),
            tooltip:  dict.value("tooltip",  or: d.tooltip),
            custom: dict.customKeys(excluding: Self.knownKeys)
        )
    }

    public static let `default` = ZIndexTokens(
        base: 0, content: 10, dropdown: 100, sticky: 200,
        overlay: 300, modal: 400, toast: 500, tooltip: 600
    )
}
