import UIKit

/// The ⋯ menu's Input and Output choices. Rebuilt each time the menu opens,
/// so they list what's connected now.
@MainActor
enum AudioRouteMenu {
    /// `pickOtherDevice` opens the system's output picker.
    static func make(router: AudioRouter, pickOtherDevice: @escaping () -> Void) -> UIMenu {
        UIMenu(options: .displayInline, children: [
            UIDeferredMenuElement.uncached { completion in
                completion(elements(router: router, pickOtherDevice: pickOtherDevice))
            },
        ])
    }

    private static func elements(router: AudioRouter, pickOtherDevice: @escaping () -> Void) -> [UIMenuElement] {
        let devices = router.devices()
        let choice = router.choice.resolved(for: devices)
        let model = UIDevice.current.model
        let builtInMicrophone = String(localized: "\(model) Microphone", bundle: .appLanguage)

        var inputs: [UIAction] = [
            .option(builtInMicrophone, icon: "iphone", isOn: choice.input == .builtIn) { router.select(.builtIn) },
        ]
        if let headset = devices.headsetMicrophone {
            inputs.append(.option(headset, icon: "headphones", isOn: choice.input == .headset) { router.select(.headset) })
        }

        var outputs: [UIAction] = []
        if let headphones = devices.headphones {
            outputs.append(.option(headphones, icon: "headphones", isOn: choice.output == .headphones) { router.select(.headphones) })
        }
        let speaker = UIAction.option(String(localized: "\(model) Speaker", bundle: .appLanguage), icon: "speaker.wave.2", isOn: choice.output == .speaker) {
            router.select(.speaker)
        }
        // A headset's microphone can't be used with the phone's speaker.
        if choice.input == .headset {
            speaker.attributes = .disabled
            speaker.subtitle = String(localized: "Needs \(builtInMicrophone)", bundle: .appLanguage)
        }
        outputs.append(speaker)
        // Headphones connected to another device, such as a Mac, show up only here.
        let otherDevice = UIAction(title: String(localized: "Other Devices…", bundle: .appLanguage), image: UIImage(systemName: "airplayaudio")) { _ in
            pickOtherDevice()
        }

        return [
            UIMenu.choice(String(localized: "Input", bundle: .appLanguage), icon: "mic", options: inputs),
            UIMenu.choice(String(localized: "Output", bundle: .appLanguage), icon: "speaker.wave.2", options: outputs, footer: otherDevice),
        ]
    }
}
