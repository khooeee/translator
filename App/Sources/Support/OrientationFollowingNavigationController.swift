import UIKit

/// Lets the screen on top decide which orientations are allowed, so Face to
/// Face can keep the phone upright while it lies flat.
final class OrientationFollowingNavigationController: UINavigationController {
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        topViewController?.supportedInterfaceOrientations ?? super.supportedInterfaceOrientations
    }
}
