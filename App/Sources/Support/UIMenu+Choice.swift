import UIKit

extension UIMenu {
    /// A submenu for picking one of `options`, with the current one shown under its title.
    static func choice(_ title: String, icon: String, options: [UIAction], footer: UIAction? = nil) -> UIMenu {
        var children: [UIMenuElement] = options
        if let footer {
            children.append(UIMenu(options: .displayInline, children: [footer]))
        }
        let menu = UIMenu(title: title, image: UIImage(systemName: icon), options: .singleSelection, children: children)
        menu.subtitle = options.first { $0.state == .on }?.title
        return menu
    }
}

extension UIAction {
    /// One option in a menu, checked while it is the current choice.
    static func option(_ title: String, icon: String? = nil, isOn: Bool, select: @escaping () -> Void) -> UIAction {
        UIAction(title: title, image: icon.flatMap { UIImage(systemName: $0) }, state: isOn ? .on : .off) { _ in select() }
    }
}
