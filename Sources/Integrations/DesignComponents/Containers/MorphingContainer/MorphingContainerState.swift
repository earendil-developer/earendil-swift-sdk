//
//  MorphingContainerState.swift
//  DesignComponents
//
//  Pure state machine and morph geometry for ``MorphingContainer``. UIKit-free
//  so the transition math and the expanded↔minimized frame interpolation can be
//  unit-tested in isolation.
//

import SwiftUI

/// The three possible states of a morphing container.
///
/// `dragging` carries the raw expansion offset (in points, `0` = minimized)
/// along the vertical axis, so the same enum represents both settled states and
/// continuous drag progress without external synchronization.
enum MorphState: Equatable {
    case minimized
    case dragging(offset: CGFloat)
    case expanded
}

extension MorphState {

    /// Expansion offset from the minimized position, in points.
    func offset(extent: CGFloat) -> CGFloat {
        switch self {
        case .minimized: 0
        case .dragging(let offset): offset
        case .expanded: extent
        }
    }

    /// Expansion progress from `0` (minimized) to `1` (expanded).
    func progress(extent: CGFloat) -> CGFloat {
        guard extent > 0 else { return 0 }
        return offset(extent: extent) / extent
    }

    /// `true` only when settled in the `.expanded` state — a drag that has
    /// travelled the full extent is still `.dragging`, not `.expanded`.
    var isExpanded: Bool {
        if case .expanded = self { return true }
        return false
    }
}

/// Pure transition math for driving ``MorphState`` from a pan gesture. Works
/// entirely in *expansion space* (a scalar where positive means "more
/// expanded"), so the sign mapping from a downward/upward drag lives at the
/// call site.
struct MorphTransition: Equatable {

    let extent: CGFloat

    /// Divides the raw velocity contribution when deciding the settled state.
    var velocityDampening: CGFloat = 5

    /// Expansion offset at which a settled decision flips from minimized to
    /// expanded.
    var expandThreshold: CGFloat { extent / 2 }

    /// Clamped dragging offset for an expansion translation applied to a
    /// starting state.
    ///
    /// - Parameters:
    ///   - startState: The settled state the gesture began from (`.minimized`
    ///     or `.expanded`).
    ///   - translation: Cumulative pan translation already mapped to expansion
    ///     space (positive = expanding, i.e. an upward drag).
    func draggingOffset(from startState: MorphState, translation: CGFloat) -> CGFloat {
        let base: CGFloat = startState.isExpanded ? extent : 0
        return min(max(base + translation, 0), extent)
    }

    /// The settled state a drag should snap to given its current expansion
    /// offset and end velocity (both in expansion space; positive expands).
    func settled(offset: CGFloat, velocity: CGFloat) -> MorphState {
        let projected = offset + velocity / velocityDampening
        return projected > expandThreshold ? .expanded : .minimized
    }
}

// MARK: - Morph geometry

/// Interpolates the container's surface between its two anchored frames: a
/// full-screen **expanded** rectangle and a small **minimized** rectangle
/// floating above the bottom safe area. Works in *full-screen* coordinates —
/// ``size`` spans the whole container (safe-area regions included) so the
/// expanded frame reaches every screen edge, and the safe-area insets only pull
/// the miniature clear of system UI. UIKit-free and value-typed so it is
/// directly testable.
struct MorphGeometry: Equatable {

    /// The size of the full container, safe-area regions included.
    var size: CGSize
    /// The device safe-area insets, used to keep the miniature clear of system
    /// UI (notch, home indicator).
    var safeArea: EdgeInsets

    var miniHeight: CGFloat
    var horizontalInset: CGFloat
    var bottomInset: CGFloat
    var miniCornerRadius: CGFloat
    var expandedCornerRadius: CGFloat

    /// Full-screen frame — edge to edge.
    var expandedFrame: CGRect {
        CGRect(origin: .zero, size: size)
    }

    /// Floating miniature frame: inset within the safe area horizontally and
    /// lifted above the bottom safe area by ``bottomInset``.
    var miniFrame: CGRect {
        CGRect(
            x: safeArea.leading + horizontalInset,
            y: size.height - safeArea.bottom - bottomInset - miniHeight,
            width: max(size.width - safeArea.leading - safeArea.trailing - (horizontalInset * 2), 0),
            height: miniHeight
        )
    }

    /// The vertical distance the surface's top edge travels between the two
    /// states — the extent the ``MorphTransition`` operates over. Floored at `1`
    /// so progress math never divides by zero during first layout.
    var extent: CGFloat {
        max(miniFrame.minY - expandedFrame.minY, 1)
    }

    /// The interpolated surface frame at an expansion progress (`0` minimized →
    /// `1` expanded).
    func frame(at progress: CGFloat) -> CGRect {
        CGRect(
            x: morphLerp(miniFrame.minX, expandedFrame.minX, progress),
            y: morphLerp(miniFrame.minY, expandedFrame.minY, progress),
            width: morphLerp(miniFrame.width, expandedFrame.width, progress),
            height: morphLerp(miniFrame.height, expandedFrame.height, progress)
        )
    }

    /// The interpolated corner radius at an expansion progress.
    func cornerRadius(at progress: CGFloat) -> CGFloat {
        morphLerp(miniCornerRadius, expandedCornerRadius, progress)
    }
}

/// Linear interpolation from `a` (at `t == 0`) to `b` (at `t == 1`).
func morphLerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
    a + (b - a) * t
}

extension EdgeInsets {

    /// Every inset multiplied by `factor` — used to grow the re-injected
    /// safe-area padding in step with the morph progress.
    func scaled(by factor: CGFloat) -> EdgeInsets {
        EdgeInsets(
            top: top * factor,
            leading: leading * factor,
            bottom: bottom * factor,
            trailing: trailing * factor
        )
    }
}
