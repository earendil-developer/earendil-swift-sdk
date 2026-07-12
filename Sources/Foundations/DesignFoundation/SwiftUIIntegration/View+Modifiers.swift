import SwiftUI

// MARK: - Elevation

public extension View {
    /// Apply a design-token elevation to the receiver. Renders the drop
    /// shadow. To also apply the Material-3-style surface tint (essential for
    /// dark themes where black shadows disappear), use ``elevated(_:shape:)``
    /// on the surface itself.
    func elevation(_ token: ElevationToken) -> some View {
        shadow(color: token.shadowColor, radius: token.radius, x: token.offsetX, y: token.offsetY)
    }

    /// Apply both the surface tint overlay (for dark themes) and the drop
    /// shadow. `shape` is used to clip the tint so it doesn't bleed past the
    /// surface's rounded corners.
    ///
    /// ```swift
    /// Card()
    ///     .background(theme.colors.surface.secondary.color)
    ///     .elevated(theme.elevation.md, shape: RoundedRectangle(cornerRadius: 12))
    /// ```
    func elevated<S: Shape>(_ token: ElevationToken, shape: S) -> some View {
        self
            .overlay {
                if let tint = token.resolvedSurfaceTint {
                    shape.fill(tint)
                }
            }
            .shadow(color: token.shadowColor, radius: token.radius, x: token.offsetX, y: token.offsetY)
    }
}

// MARK: - Typography

public extension View {
    /// Apply a typography token to a text-bearing view. Sets the font,
    /// kerning, and line spacing derived from the token.
    func typography(_ token: TypographyToken) -> some View {
        self
            .font(token.font)
            .kerning(token.letterSpacing)
            .lineSpacing(max(0, token.lineHeight - token.size))
    }

    /// Apply a typography style using its default weight. Convenience for
    /// `typography(style.token)`.
    func typography(_ style: TypographyStyle) -> some View {
        typography(style.token)
    }
}

// MARK: - Border

public extension View {
    /// Overlay a stroked rounded rectangle using theme tokens. Suitable for
    /// building bordered container atoms (cards, chips, inputs).
    func themedBorder(width: CGFloat, color: Color, cornerRadius: CGFloat) -> some View {
        overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(color, lineWidth: width)
        )
    }
}

// MARK: - Shape

public extension View {
    /// Clip the receiver to a rounded rectangle with `.continuous` corner
    /// style. Shortcut for the very common
    /// `.clipShape(RoundedRectangle(cornerRadius:style:.continuous))` idiom.
    func themedShape(_ radius: CGFloat) -> some View {
        clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

// MARK: - Color role pairings (no environment needed)

public extension View {
    /// Foreground `roles.strong` on background `roles.subtle`. The guaranteed-
    /// readable pairing for a role set — use for text sitting on a subtle
    /// colored surface (e.g. dark error text on a light error background).
    func rolePairing(_ roles: ColorRoles) -> some View {
        self
            .foregroundStyle(roles.strong.color)
            .background(roles.subtle.color)
    }

    /// Foreground `roles.onSolid` on background `roles.solid`. The pairing
    /// for content painted on a filled surface (e.g. white text on a filled
    /// primary button).
    func solidFill(_ roles: ColorRoles) -> some View {
        self
            .foregroundStyle(roles.onSolid.color)
            .background(roles.solid.color)
    }
}

// MARK: - Focus ring

public extension View {
    /// Overlay a focus ring stroked with `color` when `isFocused` is true.
    /// Non-hit-testing so it never interferes with the underlying gesture.
    func focusRing(color: Color, isFocused: Bool, radius: CGFloat, width: CGFloat = 2) -> some View {
        overlay {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .stroke(color, lineWidth: isFocused ? width : 0)
                .allowsHitTesting(false)
        }
    }
}

// MARK: - Environment-aware role selectors

/// Which text role from the theme's ``ColorTokens/TextColors`` to apply.
public enum TextRole: Sendable {
    case primary, secondary, tertiary, inverse, link
}

/// Which surface level from the theme's ``ColorTokens/SurfaceColors`` to apply.
public enum SurfaceLevel: Sendable {
    case primary, secondary, tertiary, inverse
}

public extension View {
    /// Apply a text foreground pulled from the theme's text color tokens.
    /// Reads the active ``DesignTheme`` from the SwiftUI environment.
    func textRole(_ role: TextRole) -> some View {
        modifier(TextRoleModifier(role: role))
    }

    /// Apply a background pulled from the theme's surface color tokens.
    /// Reads the active ``DesignTheme`` from the SwiftUI environment.
    func surfaceLevel(_ level: SurfaceLevel) -> some View {
        modifier(SurfaceLevelModifier(level: level))
    }
}

private struct TextRoleModifier: ViewModifier {
    let role: TextRole
    @Environment(\.designTheme) private var theme

    func body(content: Content) -> some View {
        content.foregroundStyle(color.color)
    }

    private var color: ColorToken {
        switch role {
        case .primary:   return theme.colors.text.primary
        case .secondary: return theme.colors.text.secondary
        case .tertiary:  return theme.colors.text.tertiary
        case .inverse:   return theme.colors.text.inverse
        case .link:      return theme.colors.text.link
        }
    }
}

private struct SurfaceLevelModifier: ViewModifier {
    let level: SurfaceLevel
    @Environment(\.designTheme) private var theme

    func body(content: Content) -> some View {
        content.background(color.color)
    }

    private var color: ColorToken {
        switch level {
        case .primary:   return theme.colors.surface.primary
        case .secondary: return theme.colors.surface.secondary
        case .tertiary:  return theme.colors.surface.tertiary
        case .inverse:   return theme.colors.surface.inverse
        }
    }
}
