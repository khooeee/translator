import UIKit

/// The ⋯ menu's Input and Output choices. Rebuilt each time the menu opens,
/// so they list what's connected now.
@MainActor
enum AudioRouteMenu {
    static func make(router: AudioRouter) -> UIMenu {
        UIMenu(options: .displayInline, children: [
            UIDeferredMenuElement.uncached { completion in
                completion(elements(router: router))
            },
        ])
    }

    private static func elements(router: AudioRouter) -> [UIMenuElement] {
        let devices = router.devices()
        let choice = router.choice.resolved(for: devices)
        let model = UIDevice.current.model
        let builtInMicrophone = String(localized: "\(model) Microphone")

        var inputs = [
            option(builtInMicrophone, icon: "iphone", isOn: choice.input == .builtIn) { router.select(.builtIn) },
        ]
        if let headset = devices.headsetMicrophone {
            inputs.append(option(headset, icon: "headphones", isOn: choice.input == .headset) { router.select(.headset) })
        }

        var outputs: [UIAction] = []
        if let headphones = devices.headphones {
            outputs.append(option(headphones, icon: "headphones", isOn: choice.output == .headphones) { router.select(.headphones) })
        }
        let speaker = option(String(localized: "\(model) Speaker"), icon: "speaker.wave.2", isOn: choice.output == .speaker) {
            router.select(.speaker)
        }
        // A headset's microphone can't be used with the phone's speaker.
        if choice.input == .headset {
            speaker.attributes = .disabled
            speaker.subtitle = String(localized: "Needs \(builtInMicrophone)")
        }
        outputs.append(speaker)

        return [
            submenu(String(localized: "Input"), icon: "mic", options: inputs),
            submenu(String(localized: "Output"), icon: "speaker.wave.2", options: outputs),
        ]
    }

    private static func submenu(_ title: String, icon: String, options: [UIAction]) -> UIMenu {
        let menu = UIMenu(title: title, image: UIImage(systemName: icon), options: .singleSelection, children: options)
        menu.subtitle = options.first { $0.state == .on }?.title
        return menu
    }

    private static func option(_ title: String, icon: String, isOn: Bool, select: @escaping () -> Void) -> UIAction {
        UIAction(title: title, image: UIImage(systemName: icon), state: isOn ? .on : .off) { _ in select() }
    }
}
