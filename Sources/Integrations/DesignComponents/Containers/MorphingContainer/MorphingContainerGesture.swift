//
//  MorphingContainerGesture.swift
//  DesignComponents
//
//  UIKit pan gesture bridge for ``MorphingContainer``. Only begins for vertical
//  drags in the direction that can change state (down to collapse when
//  expanded, up to expand when minimized), and coordinates with a scroll view
//  in the expanded content according to the configured
//  ``MorphGestureCoordination``.
//

#if canImport(UIKit) && !os(watchOS)
import SwiftUI
import UIKit

struct MorphingContainerGesture: UIGestureRecognizerRepresentable {

    var isEnabled: Bool
    var coordination: MorphGestureCoordination
    @Binding var isExpanded: Bool
    var handle: (UIPanGestureRecognizer) -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let gesture = UIPanGestureRecognizer()
        gesture.delegate = context.coordinator
        gesture.maximumNumberOfTouches = 1
        return gesture
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        // Refresh the coordinator's snapshot so coordination/state changes take
        // effect — otherwise the delegate keeps using the values captured when
        // it was first created.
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
        var parent: MorphingContainerGesture

        init(parent: MorphingContainerGesture) {
            self.parent = parent
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let panGesture = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            let velocity = panGesture.velocity(in: panGesture.view)
            // Vertical drags only — let horizontal swipes through untouched.
            guard abs(velocity.y) > abs(velocity.x) else { return false }

            // Expansion component: an upward drag (negative y) expands.
            let expanding = -velocity.y
            if parent.isExpanded {
                // Expanded: only a downward drag (collapsing) may begin.
                return expanding < 0
            } else {
                // Minimized: only an upward drag (expanding) may begin.
                return expanding > 0
            }
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            switch parent.coordination {
            case .yieldToScrollView:
                guard parent.isExpanded,
                      let scrollView = otherGestureRecognizer.view as? UIScrollView else { return false }
                return Self.scrollViewIsAtTop(scrollView)
            case .standalone:
                return false
            }
        }

        /// `true` when the scroll view can no longer scroll upward, so a
        /// downward drag should collapse the container instead of rubber-banding.
        private static func scrollViewIsAtTop(_ scrollView: UIScrollView) -> Bool {
            scrollView.contentOffset.y <= -scrollView.adjustedContentInset.top
        }
    }
}

#endif
