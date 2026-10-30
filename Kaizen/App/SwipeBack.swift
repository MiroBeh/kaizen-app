import UIKit

/// Every pushed screen draws its own header under `.navigationBarHidden(true)`,
/// which also switches off the edge swipe back. This switches it on again, once,
/// for every stack in the app — swiping back is how iOS goes back, and the
/// header's chevron sits in the corner a thumb reaches last.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    /// Never on the root: there is nothing to go back to, and a swipe that
    /// began a pop with no screen beneath freezes the stack.
    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}
