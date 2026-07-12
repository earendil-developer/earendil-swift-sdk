//
//  Drawer+Environment.swift
//  DesignComponents
//
//  Environment values published by ``Drawer`` so that descendant views can
//  react to the reveal progress without receiving it through closures.
//

import SwiftUI

public extension EnvironmentValues {

    /// The current reveal progress of an enclosing ``Drawer``, from `0` (fully
    /// closed) to `1` (fully open).
    ///
    /// Views placed inside a `Drawer`'s panel or content closure can read this
    /// value to animate along with the reveal gesture.
    ///
    /// ```swift
    /// struct DrawerHeader: View {
    ///     @Environment(\.drawerProgress) private var progress
    ///
    ///     var body: some View {
    ///         Text("Menu").opacity(progress)
    ///     }
    /// }
    /// ```
    ///
    /// Defaults to `0` outside of a `Drawer`.
    @Entry var drawerProgress: CGFloat = 0
}
