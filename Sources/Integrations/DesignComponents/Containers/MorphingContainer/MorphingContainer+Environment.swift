//
//  MorphingContainer+Environment.swift
//  DesignComponents
//
//  Environment values published by ``MorphingContainer`` so that descendant
//  views can react to the morph progress without receiving it through closures.
//

import SwiftUI

public extension EnvironmentValues {

    /// The current morph progress of an enclosing ``MorphingContainer``, from
    /// `0` (fully minimized) to `1` (fully expanded).
    ///
    /// Views placed inside a `MorphingContainer`'s `minimized` or `expanded`
    /// closure can read this value to cross-fade, translate, or scale artwork
    /// and controls in lock-step with the drag gesture.
    ///
    /// ```swift
    /// struct Artwork: View {
    ///     @Environment(\.morphProgress) private var progress
    ///
    ///     var body: some View {
    ///         Image("cover").opacity(progress)
    ///     }
    /// }
    /// ```
    ///
    /// Defaults to `0` outside of a `MorphingContainer`.
    @Entry var morphProgress: CGFloat = 0
}
