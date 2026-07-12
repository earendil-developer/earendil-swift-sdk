//
//  DrawerState.swift
//  DesignComponents
//
//  Pure state machine and edge geometry for ``Drawer``. UIKit-free so the
//  transition and direction math can be unit-tested in isolation.
//

import SwiftUI

/// The three possible states of a drawer.
///
/// `dragging` carries the raw reveal offset (in points, `0` = closed) along the
/// drawer's axis, so the same enum represents both settled states and
/// continuous drag progress without external synchronization.
enum DrawerState: Equatable {
    case closed
    case dragging(offset: CGFloat)
    case open
}

extension DrawerState {

    /// Reveal offset from the closed position, in points.
    func offset(extent: CGFloat) -> CGFloat {
        switch self {
        case .closed: 0
        case .dragging(let offset): offset
        case .open: extent
        }
    }

    /// Reveal progress from 0 (closed) to 1 (open).
    func progress(extent: CGFloat) -> CGFloat {
        guard extent > 0 else { return 0 }
        return offset(extent: extent) / extent
    }

    /// `true` only when settled in the `.open` state — a drag that has
    /// travelled the full extent is still `.dragging`, not `.open`.
    var isOpen: Bool {
        if case .open = self { return true }
        return false
    }
}

/// Pure transition math for driving ``DrawerState`` from a pan gesture. Works
/// entirely in *reveal space* (a scalar where positive means "more open"), so
/// it is identical for every edge — the edge-specific sign mapping lives in
/// ``SwiftUICore/Edge`` below.
struct DrawerTransition: Equatable {

    let extent: CGFloat

    /// Divides the raw velocity contribution when deciding the settled state.
    var velocityDampening: CGFloat = 5

    /// Reveal offset at which a settled decision flips from closed to open.
    var openThreshold: CGFloat { extent / 2 }

    /// Clamped dragging offset for a reveal translation applied to a starting
    /// state.
    ///
    /// - Parameters:
    ///   - startState: The settled state the gesture began from (`.closed` or
    ///     `.open`).
    ///   - translation: Cumulative pan translation already mapped to reveal
    ///     space (positive = opening).
    func draggingOffset(from startState: DrawerState, translation: CGFloat) -> CGFloat {
        let base: CGFloat = startState.isOpen ? extent : 0
        return min(max(base + translation, 0), extent)
    }

    /// The settled state a drag should snap to given its current reveal offset
    /// and end velocity (both in reveal space; positive opens).
    func settled(offset: CGFloat, velocity: CGFloat) -> DrawerState {
        let projected = offset + velocity / velocityDampening
        return projected > openThreshold ? .open : .closed
    }
}

// MARK: - Edge geometry

extension Edge {

    /// The axis the drawer slides along.
    var drawerAxis: Axis {
        (self == .leading || self == .trailing) ? .horizontal : .vertical
    }

    /// The sign that maps an along-axis pan (or the reveal offset) to the
    /// opening direction: `+1` when a positive translation opens the drawer
    /// (leading, top), `-1` when a negative one does (trailing, bottom).
    var revealSign: CGFloat {
        (self == .leading || self == .top) ? 1 : -1
    }

    /// Projects a translation/velocity vector onto reveal space — positive
    /// means "toward open".
    func revealComponent(_ vector: CGSize) -> CGFloat {
        let along = drawerAxis == .horizontal ? vector.width : vector.height
        return revealSign * along
    }

    /// Whether a gesture vector is primarily along the drawer's axis (used to
    /// reject cross-axis swipes before the pan begins).
    func isAlongAxis(_ vector: CGSize) -> Bool {
        switch drawerAxis {
        case .horizontal: abs(vector.width) > abs(vector.height)
        case .vertical: abs(vector.height) > abs(vector.width)
        }
    }

    /// The content's translation for a given reveal offset — the drawer is
    /// anchored to the edge and the main content is pushed away from it.
    func contentTranslation(reveal: CGFloat) -> CGSize {
        switch drawerAxis {
        case .horizontal: CGSize(width: revealSign * reveal, height: 0)
        case .vertical: CGSize(width: 0, height: revealSign * reveal)
        }
    }

    /// The `ZStack` alignment that pins the drawer to its edge.
    var drawerAlignment: Alignment {
        switch self {
        case .leading: .leading
        case .trailing: .trailing
        case .top: .top
        case .bottom: .bottom
        }
    }
}
