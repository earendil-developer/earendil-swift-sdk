import SwiftUI
import DesignFoundation

// MARK: - Public API

/// A screen that renders every token category exposed by a ``DesignTheme``.
///
/// Ships in the standalone `DesignFoundationDebug` product so it can be
/// linked only in Debug configurations of a client app. Use it during design
/// QA, when a new client theme lands, or as a reference while wiring up
/// client atoms.
///
/// ```swift
/// // Package.swift of the client app:
/// // .product(name: "DesignFoundationDebug", package: "DesignFoundation",
/// //          condition: .when(configuration: .debug))
///
/// import DesignFoundationDebug
///
/// var body: some View {
///     ContentView()
///         .designThemeShowcaseSheet(isPresented: $showsShowcase)
/// }
/// ```
public struct DesignThemeShowcase: View {

    @Environment(\.designTheme) private var envTheme
    @Environment(\.dismiss) private var dismiss
    private let override: DesignTheme?

    public init(theme: DesignTheme? = nil) {
        self.override = theme
    }

    private var theme: DesignTheme { override ?? envTheme }

    public var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 32) {
                    header
                    section("Colors")      { ColorsShowcase(colors: theme.colors) }
                    section("Typography")  { TypographyShowcase(typography: theme.typography) }
                    section("Spacing")     { SpacingShowcase(spacing: theme.spacing, accent: theme.colors.brand.solid.color) }
                    section("Radii")       { RadiiShowcase(radii: theme.radii, fill: theme.colors.brand.solid.color) }
                    section("Elevation")   { ElevationShowcase(elevation: theme.elevation, surface: theme.colors.surface.primary.color) }
                    section("Borders")     { BordersShowcase(borders: theme.borders) }
                    section("Motion")      { MotionShowcase(motion: theme.motion, accent: theme.colors.brand.solid.color) }
                    section("Icons")       { IconsShowcase(icons: theme.icons, tint: theme.colors.text.primary.color) }
                    section("Layout")      { LayoutShowcase(layout: theme.layout) }
                    section("Z-Index")     { ZIndexShowcase(zIndex: theme.zIndex) }
                    section("Modifiers")     { ModifiersShowcase(theme: theme) }
                    section("Accessibility") { AccessibilityShowcase(theme: theme) }
                }
                .padding()
            }
            .navigationTitle("Design Theme")
            #if os(iOS) || os(visionOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    // MARK: - Layout helpers

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(theme.name).font(.largeTitle).bold()
            HStack(spacing: 8) {
                Label(theme.colorScheme.rawValue.capitalized,
                      systemImage: theme.colorScheme == .dark ? "moon.fill" : "sun.max.fill")
                if theme.isHighContrast {
                    Label("High contrast", systemImage: "circle.lefthalf.filled")
                }
                Spacer()
                Text("id: \(theme.id)").font(.footnote.monospaced())
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.title2).bold()
            content()
        }
    }
}

// MARK: - Sheet modifier

public extension View {
    /// Presents the debug ``DesignThemeShowcase`` as a modal sheet. Available
    /// only in Debug builds.
    func designThemeShowcaseSheet(isPresented: Binding<Bool>, theme: DesignTheme? = nil) -> some View {
        sheet(isPresented: isPresented) {
            DesignThemeShowcase(theme: theme)
        }
    }
}

// MARK: - Colors

private struct ColorsShowcase: View {
    let colors: ColorTokens

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            rolesGroup("Brand", roles: colors.brand.roles, extras: brandExtras)
            rolesGroup("Feedback · Success", roles: colors.feedback.success)
            rolesGroup("Feedback · Warning", roles: colors.feedback.warning)
            rolesGroup("Feedback · Error",   roles: colors.feedback.error)
            rolesGroup("Feedback · Info",    roles: colors.feedback.info)
            subgroup("Surface", tokens: surfaceTokens)
            subgroup("Text", tokens: textTokens)
            subgroup("Border", tokens: borderTokens)
            subgroup("Neutral", tokens: neutralTokens)
        }
    }

    private var brandExtras: [(String, ColorToken)] {
        colors.brand.custom.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    private func rolesGroup(_ title: String, roles: ColorRoles, extras: [(String, ColorToken)] = []) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            // Pairing preview: strong text on subtle background.
            HStack(spacing: 0) {
                Text("Aa strong on subtle")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(roles.strong.color)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(roles.subtle.color)
                Text("onSolid")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(roles.onSolid.color)
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(roles.solid.color)
            }
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(roles.moderate.color, lineWidth: 1)
            )

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                ForEach(rolePairs(roles) + extras, id: \.0) { name, token in
                    ColorChip(name: name, token: token)
                }
            }
        }
    }

    private func rolePairs(_ r: ColorRoles) -> [(String, ColorToken)] {
        [("subtle", r.subtle), ("moderate", r.moderate), ("strong", r.strong), ("solid", r.solid), ("onSolid", r.onSolid)]
    }
    private var surfaceTokens: [(String, ColorToken)] {
        [("primary", colors.surface.primary),
         ("secondary", colors.surface.secondary),
         ("tertiary", colors.surface.tertiary),
         ("inverse", colors.surface.inverse)]
        + colors.surface.custom.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }
    private var textTokens: [(String, ColorToken)] {
        [("primary", colors.text.primary),
         ("secondary", colors.text.secondary),
         ("tertiary", colors.text.tertiary),
         ("inverse", colors.text.inverse),
         ("link", colors.text.link)]
        + colors.text.custom.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }
    private var borderTokens: [(String, ColorToken)] {
        [("primary", colors.border.primary),
         ("secondary", colors.border.secondary),
         ("focus", colors.border.focus)]
        + colors.border.custom.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }
    private var neutralTokens: [(String, ColorToken)] {
        colors.neutral.palette
            .sorted { $0.key < $1.key }
            .map { (String($0.key), $0.value) }
    }

    private func subgroup(_ title: String, tokens: [(String, ColorToken)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                ForEach(tokens, id: \.0) { name, token in
                    ColorChip(name: name, token: token)
                }
            }
        }
    }
}

private struct ColorChip: View {
    let name: String
    let token: ColorToken

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(token.color)
                .frame(height: 48)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color.secondary.opacity(0.25), lineWidth: 0.5)
                )
            Text(name).font(.footnote).lineLimit(1)
            Text(token.hex).font(.caption2.monospaced()).foregroundStyle(.secondary).lineLimit(1)
        }
    }
}

// MARK: - Typography

private struct TypographyShowcase: View {
    let typography: TypographyTokens

    private var rows: [(String, TypographyStyle)] {
        [("titleLarge",  typography.titleLarge),
         ("title",       typography.title),
         ("headline",    typography.headline),
         ("body",        typography.body),
         ("callout",     typography.callout),
         ("subheadline", typography.subheadline),
         ("footnote",    typography.footnote),
         ("caption",     typography.caption),
         ("label",       typography.label)]
        + typography.custom.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(rows, id: \.0) { name, style in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(name).font(.footnote.monospaced()).foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(style.size))pt · \(weightName(style.defaultWeight)) · lh \(Int(style.lineHeight))")
                            .font(.footnote.monospaced()).foregroundStyle(.secondary)
                    }
                    Text("The quick brown fox").typography(style)
                }
            }
        }
    }

    private func weightName(_ w: Font.Weight) -> String {
        if w == .ultraLight { return "ultraLight" }
        if w == .thin       { return "thin" }
        if w == .light      { return "light" }
        if w == .regular    { return "regular" }
        if w == .medium     { return "medium" }
        if w == .semibold   { return "semibold" }
        if w == .bold       { return "bold" }
        if w == .heavy      { return "heavy" }
        if w == .black      { return "black" }
        return "custom"
    }
}

// MARK: - Spacing

private struct SpacingShowcase: View {
    let spacing: SpacingTokens
    let accent: Color

    private var rows: [(String, CGFloat)] {
        [("none", spacing.none), ("xxs", spacing.xxs), ("xs", spacing.xs),
         ("sm", spacing.sm), ("md", spacing.md), ("lg", spacing.lg),
         ("xl", spacing.xl), ("xxl", spacing.xxl)]
        + spacing.custom.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(rows, id: \.0) { name, value in
                HStack(spacing: 12) {
                    Text(name).font(.footnote.monospaced()).frame(width: 44, alignment: .leading)
                    RoundedRectangle(cornerRadius: 2).fill(accent).frame(width: max(value, 1), height: 12)
                    Text("\(formatted(value))pt").font(.caption.monospaced()).foregroundStyle(.secondary)
                    Spacer()
                }
            }
        }
    }
}

// MARK: - Radii

private struct RadiiShowcase: View {
    let radii: RadiusTokens
    let fill: Color

    private var rows: [(String, CGFloat)] {
        [("none", radii.none), ("sm", radii.sm), ("md", radii.md),
         ("lg", radii.lg), ("xl", radii.xl), ("full", radii.full)]
        + radii.custom.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 12)], spacing: 12) {
            ForEach(rows, id: \.0) { name, value in
                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: min(value, 32), style: .continuous)
                        .fill(fill.opacity(0.85))
                        .frame(height: 56)
                    Text(name).font(.footnote.monospaced())
                    Text(formattedRadius(value)).font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func formattedRadius(_ value: CGFloat) -> String {
        value >= 999 ? "full" : "\(Int(value))pt"
    }
}

// MARK: - Elevation

private struct ElevationShowcase: View {
    let elevation: ElevationTokens
    let surface: Color

    private var rows: [(String, ElevationToken)] {
        [("none", elevation.none), ("sm", elevation.sm), ("md", elevation.md),
         ("lg", elevation.lg), ("xl", elevation.xl)]
        + elevation.custom.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 24)], spacing: 24) {
            ForEach(rows, id: \.0) { name, token in
                VStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(surface)
                        .frame(height: 60)
                        .elevated(token, shape: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Text(name).font(.footnote.monospaced())
                    Text(elevationCaption(token))
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 8)
    }

    private func elevationCaption(_ token: ElevationToken) -> String {
        let base = "r\(Int(token.radius))·y\(Int(token.offsetY))·\(Int(token.opacity * 100))%"
        if token.surfaceTint != nil, token.surfaceTintOpacity > 0 {
            return base + "·tint\(Int(token.surfaceTintOpacity * 100))%"
        }
        return base
    }
}

// MARK: - Borders

private struct BordersShowcase: View {
    let borders: BorderTokens

    private var widthRows: [(String, CGFloat)] {
        [("none", borders.widths.none),
         ("hairline", borders.widths.hairline),
         ("thin", borders.widths.thin),
         ("medium", borders.widths.medium),
         ("thick", borders.widths.thick)]
        + borders.widths.custom.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("style:").font(.footnote.monospaced()).foregroundStyle(.secondary)
                Text(borders.style.rawValue).font(.footnote.monospaced())
                Spacer()
                RoundedRectangle(cornerRadius: 4)
                    .fill(borders.defaultColor)
                    .frame(width: 24, height: 12)
                Text("default").font(.caption2.monospaced()).foregroundStyle(.secondary)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 12)], spacing: 12) {
                ForEach(widthRows, id: \.0) { name, width in
                    VStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(borders.defaultColor, lineWidth: max(width, 0.5))
                            .frame(height: 44)
                        Text(name).font(.footnote.monospaced())
                        Text("\(formatted(width))pt").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

// MARK: - Motion

private struct MotionShowcase: View {
    let motion: MotionTokens
    let accent: Color
    @State private var toggled = false

    private var durationRows: [(String, Double)] {
        [("instant", motion.durations.instant),
         ("fast", motion.durations.fast),
         ("standard", motion.durations.standard),
         ("slow", motion.durations.slow)]
        + motion.durations.custom.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    private var easingRows: [(String, Animation)] {
        [("linear",    motion.easings.linear),
         ("easeIn",    motion.easings.easeIn),
         ("easeOut",   motion.easings.easeOut),
         ("easeInOut", motion.easings.easeInOut),
         ("spring",    motion.easings.spring)]
        + motion.easings.custom.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Durations").font(.headline)
                ForEach(durationRows, id: \.0) { name, value in
                    HStack {
                        Text(name).font(.footnote.monospaced()).foregroundStyle(.secondary)
                        Spacer()
                        Text("\(String(format: "%.2f", value))s").font(.footnote.monospaced())
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Easings").font(.headline)
                    Spacer()
                    Button(toggled ? "Reset" : "Animate") {
                        withAnimation(nil) { toggled.toggle() }
                    }
                    .buttonStyle(.bordered)
                }
                ForEach(easingRows, id: \.0) { name, animation in
                    EasingRow(name: name, animation: animation, accent: accent, toggled: toggled)
                }
            }
        }
    }
}

private struct EasingRow: View {
    let name: String
    let animation: Animation
    let accent: Color
    let toggled: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text(name).font(.footnote.monospaced()).frame(width: 72, alignment: .leading)
            GeometryReader { geo in
                Circle()
                    .fill(accent)
                    .frame(width: 16, height: 16)
                    .offset(x: toggled ? max(geo.size.width - 16, 0) : 0)
                    .animation(animation, value: toggled)
            }
            .frame(height: 16)
        }
    }
}

// MARK: - Icons

private struct IconsShowcase: View {
    let icons: IconTokens
    let tint: Color

    private var sizeRows: [(String, CGFloat)] {
        [("xs", icons.sizes.xs), ("sm", icons.sizes.sm), ("md", icons.sizes.md),
         ("lg", icons.sizes.lg), ("xl", icons.sizes.xl)]
        + icons.sizes.custom.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom, spacing: 16) {
                ForEach(sizeRows, id: \.0) { name, value in
                    VStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: value, height: value)
                            .foregroundStyle(tint)
                        Text(name).font(.footnote.monospaced())
                        Text("\(Int(value))pt").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }

            if !icons.mapping.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Mapping").font(.headline)
                    ForEach(icons.mapping.sorted { $0.key < $1.key }, id: \.key) { alias, concrete in
                        HStack {
                            Image(systemName: concrete).frame(width: 20, height: 20)
                            Text(alias).font(.footnote.monospaced())
                            Spacer()
                            Text(concrete).font(.footnote.monospaced()).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Layout

private struct LayoutShowcase: View {
    let layout: LayoutTokens

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            group("Breakpoints", rows: [
                ("sm", layout.breakpoints.sm), ("md", layout.breakpoints.md),
                ("lg", layout.breakpoints.lg), ("xl", layout.breakpoints.xl)
            ] + layout.breakpoints.custom.sorted { $0.key < $1.key }.map { ($0.key, $0.value) })

            group("Containers", rows: [
                ("sm", layout.containers.sm), ("md", layout.containers.md),
                ("lg", layout.containers.lg), ("xl", layout.containers.xl)
            ] + layout.containers.custom.sorted { $0.key < $1.key }.map { ($0.key, $0.value) })

            HStack {
                Text("gridSpacing").font(.footnote.monospaced()).foregroundStyle(.secondary)
                Spacer()
                Text("\(formatted(layout.gridSpacing))pt").font(.footnote.monospaced())
            }
            HStack {
                Text("gridColumns").font(.footnote.monospaced()).foregroundStyle(.secondary)
                Spacer()
                Text("\(layout.gridColumns)").font(.footnote.monospaced())
            }
        }
    }

    private func group(_ title: String, rows: [(String, CGFloat)]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline)
            ForEach(rows, id: \.0) { name, value in
                HStack {
                    Text(name).font(.footnote.monospaced()).foregroundStyle(.secondary)
                    Spacer()
                    Text("\(formatted(value))pt").font(.footnote.monospaced())
                }
            }
        }
    }
}

// MARK: - Z-Index

private struct ZIndexShowcase: View {
    let zIndex: ZIndexTokens

    private var rows: [(String, Double)] {
        [("base", zIndex.base), ("content", zIndex.content), ("dropdown", zIndex.dropdown),
         ("sticky", zIndex.sticky), ("overlay", zIndex.overlay), ("modal", zIndex.modal),
         ("toast", zIndex.toast), ("tooltip", zIndex.tooltip)]
        + zIndex.custom.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(rows, id: \.0) { name, value in
                HStack {
                    Text(name).font(.footnote.monospaced()).foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int(value))").font(.footnote.monospaced())
                }
            }
        }
    }
}

// MARK: - Formatting

private func formatted(_ value: CGFloat) -> String {
    value.truncatingRemainder(dividingBy: 1) == 0
        ? String(Int(value))
        : String(format: "%.1f", Double(value))
}

// MARK: - Modifiers showcase

private struct ModifiersShowcase: View {
    let theme: DesignTheme
    @State private var focused: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            group("rolePairing / solidFill") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                    rolePreview("brand",   roles: theme.colors.brand.roles)
                    rolePreview("success", roles: theme.colors.feedback.success)
                    rolePreview("warning", roles: theme.colors.feedback.warning)
                    rolePreview("error",   roles: theme.colors.feedback.error)
                    rolePreview("info",    roles: theme.colors.feedback.info)
                }
            }

            group("textRole (env-aware)") {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Primary — the loudest role").textRole(.primary)
                    Text("Secondary — supporting content").textRole(.secondary)
                    Text("Tertiary — subtle hints").textRole(.tertiary)
                    Text("Link — actionable").textRole(.link)
                }
                .font(.callout)
            }

            group("surfaceLevel (env-aware)") {
                HStack(spacing: 8) {
                    surfaceSwatch("primary",   .primary)
                    surfaceSwatch("secondary", .secondary)
                    surfaceSwatch("tertiary",  .tertiary)
                    surfaceSwatch("inverse",   .inverse)
                }
            }

            group("themedShape (\(Int(theme.radii.lg))pt)") {
                Text("Clipped continuous corners")
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .foregroundStyle(theme.colors.text.inverse.color)
                    .background(theme.colors.brand.solid.color)
                    .themedShape(theme.radii.lg)
            }

            group("focusRing") {
                HStack(spacing: 12) {
                    Text("Tap to toggle focus")
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(theme.colors.surface.secondary.color)
                        .themedShape(theme.radii.md)
                        .focusRing(color: theme.colors.border.focus.color,
                                   isFocused: focused,
                                   radius: theme.radii.md)
                        .onTapGesture { focused.toggle() }
                    Text(focused ? "focused" : "idle")
                        .font(.footnote.monospaced())
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func rolePreview(_ name: String, roles: ColorRoles) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name).font(.caption2.monospaced()).foregroundStyle(.secondary)
            HStack(spacing: 4) {
                Text("Aa")
                    .font(.footnote.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .rolePairing(roles)
                    .themedShape(8)
                Text("Aa")
                    .font(.footnote.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .solidFill(roles)
                    .themedShape(8)
            }
        }
    }

    private func surfaceSwatch(_ name: String, _ level: SurfaceLevel) -> some View {
        VStack(spacing: 4) {
            Rectangle()
                .fill(Color.clear)
                .frame(height: 48)
                .surfaceLevel(level)
                .themedShape(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color.secondary.opacity(0.25), lineWidth: 0.5)
                )
            Text(name).font(.caption2.monospaced())
        }
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.footnote.monospaced()).foregroundStyle(.secondary)
            content()
        }
    }
}

// MARK: - Accessibility showcase

private struct AccessibilityShowcase: View {
    let theme: DesignTheme

    private var issues: [AccessibilityIssue] { AccessibilityAudit().audit(theme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if issues.isEmpty {
                Label("Every checked pairing meets WCAG AA (4.5:1)", systemImage: "checkmark.seal.fill")
                    .font(.footnote)
                    .foregroundStyle(.green)
            } else {
                ForEach(issues, id: \.path) { issue in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(issue.path).font(.footnote.monospaced())
                            Text(String(format: "%.2f:1 · needs %.1f:1", issue.ratio, issue.required))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        preview(issue)
                    }
                }
            }
        }
    }

    private func preview(_ issue: AccessibilityIssue) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color(hex: issue.background) ?? .clear)
            Text("Ag")
                .font(.caption2.bold())
                .foregroundStyle(Color(hex: issue.foreground) ?? .clear)
        }
        .frame(width: 48, height: 30)
        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(.quaternary))
    }
}

// MARK: - Preview

#Preview("Design Theme Showcase") {
    DesignThemeShowcase(theme: .fallback)
}
