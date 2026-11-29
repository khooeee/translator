import AVKit
import os
import UIKit

/// The system's output picker, the same one as in Control Center. Only it can
/// move Bluetooth headphones from another device, such as a Mac, to this one.
///
/// Its view must be in a window, but stays invisible: a menu item opens it.
@MainActor
final class SystemRoutePicker: NSObject, @preconcurrency AVRoutePickerViewDelegate {
    private static let log = Logger(subsystem: "InworldTranslator", category: "audio")
    let view = AVRoutePickerView()
    var onDismiss: (() -> Void)?

    override init() {
        super.init()
        view.delegate = self
        view.alpha = 0
        view.isUserInteractionEnabled = false
        view.accessibilityElementsHidden = true
    }

    /// AVRoutePickerView has no method to open it; its own button does.
    func present() {
        guard let button = Self.firstControl(in: view) else {
            Self.log.error("The system output picker has no button to open it")
            return
        }
        button.sendActions(for: button.allControlEvents.contains(.touchUpInside) ? .touchUpInside : .primaryActionTriggered)
    }

    func routePickerViewDidEndPresentingRoutes(_ routePickerView: AVRoutePickerView) {
        onDismiss?()
    }

    private static func firstControl(in view: UIView) -> UIControl? {
        for subview in view.subviews {
            if let control = subview as? UIControl { return control }
            if let control = firstControl(in: subview) { return control }
        }
        return nil
    }
}
