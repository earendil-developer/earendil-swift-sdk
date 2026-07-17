//
//  DrawerGesture.swift
//  DesignComponents
//
//  UIKit pan gesture bridge for ``Drawer``. Coordinates with other gesture
//  recognizers according to the configured ``DrawerGestureCoordination``, and
//  only begins for swipes along the drawer's own axis.
//

#if canImport(UIKit) && !os(watchOS)
import SwiftUI
import UIKit

struct DrawerGesture: UIGestureRecognizerRepresentable {

    var edge: Edge
    var isEnabled: Bool
    var coordination: DrawerGestureCoordination
    @Binding var isExpanded: Bool
    var handle: (UIPanGestureRecognizer) -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let gesture = UIPanGestureRecognizer()
        gesture.delegate = context.coordinator
        gesture.maximumNumberOfTouches = 1
        return gesture
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        // Refresh the coordinator's snapshot so edge/coordination/handle
        // changes (e.g. switching edge) take effect — otherwise the delegate
        // keeps using the values captured when it was first created.
        context.coordinator.parent = self
        recognizer.isEnabled = isEnabled
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        handle(recognizer)
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: DrawerGesture

        init(parent: DrawerGesture) {
            self.parent = parent
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let panGesture = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            let velocity = panGesture.velocity(in: panGesture.view)
            let vector = CGSize(width: velocity.x, height: velocity.y)
            guard parent.edge.isAlongAxis(vector) else { return false }

            // Positive reveal component opens; negative closes (only while open).
            let opening = parent.edge.revealComponent(vector)
            if opening > 0 { return true }
            if opening < 0 { return parent.isExpanded }
            return false
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            switch parent.coordination {
            case .yieldToScrollView:
                guard let scrollView = otherGestureRecognizer.view as? UIScrollView else { return false }
                return Self.scrollViewIsAtLeadingEdge(scrollView, for: parent.edge)
            case .standalone:
                return false
            }
        }

        /// `true` when the scroll view can no longer scroll toward the drawer's
        /// edge, so the drawer gesture may take over.
        private static func scrollViewIsAtLeadingEdge(_ scrollView: UIScrollView, for edge: Edge) -> Bool {
            let offset = scrollView.contentOffset
            switch edge {
            case .leading: return offset.x <= 0
            case .top: return offset.y <= 0
            case .trailing: return offset.x >= max(0, scrollView.contentSize.width - scrollView.bounds.width)
            case .bottom: return offset.y >= max(0, scrollView.contentSize.height - scrollView.bounds.height)
            }
        }
    }
}

#endif
