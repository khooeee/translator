import UIKit

/// The window supplies the preset, alongside the system's light or dark appearance.
enum ThemePreset: String, CaseIterable, UITraitDefinition, Sendable {
    case rose, ocean, forest, iris, amber, slate

    static let defaultValue = ThemePreset.rose
    static let affectsColorAppearance = true

    var title: String {
        switch self {
        case .rose: String(localized: "Rose", bundle: .appLanguage)
        case .ocean: String(localized: "Ocean", bundle: .appLanguage)
        case .forest: String(localized: "Forest", bundle: .appLanguage)
        case .iris: String(localized: "Iris", bundle: .appLanguage)
        case .amber: String(localized: "Amber", bundle: .appLanguage)
        case .slate: String(localized: "Slate", bundle: .appLanguage)
        }
    }

    struct Palette {
        typealias Pair = (light: UInt32, dark: UInt32)

        let accent: Pair
        let canvas: Pair
        let original: Pair
        let translated: Pair
        let outline: Pair
        let secondaryText: Pair

        // Both gradients end at primary. Buttons need darker stops for their white titles.
        let primary: UInt32
        let button: (start: UInt32, middle: UInt32)
        let artwork: (start: UInt32, middle: UInt32)
    }

    var palette: Palette {
        switch self {
        case .rose:
            Palette(
                accent: (0xA51C56, 0xFFA9C7), canvas: (0xFFF6F5, 0x20151E),
                original: (0xFFE3EB, 0x482539), translated: (0xFFFFFF, 0x30222C),
                outline: (0xEFD3DC, 0x664354), secondaryText: (0x75515F, 0xDBB8C8),
                primary: 0xB8236E, button: (0xB5433D, 0xBB285D), artwork: (0xFF8A5B, 0xF0457A)
            )
        case .ocean:
            Palette(
                accent: (0x00559E, 0x90D7FF), canvas: (0xF2F9FF, 0x0D1927),
                original: (0xD9EEFF, 0x153854), translated: (0xFFFFFF, 0x17293B),
                outline: (0xBDD9EF, 0x385B76), secondaryText: (0x405F76, 0xB3D0E5),
                primary: 0x2949B5, button: (0x007481, 0x0061B0), artwork: (0x48DBC8, 0x268AE7)
            )
        case .forest:
            Palette(
                accent: (0x006247, 0x8BE5B8), canvas: (0xF2FAF4, 0x0F1D18),
                original: (0xD8F1E1, 0x1A3C30), translated: (0xFCFFFD, 0x192D24),
                outline: (0xBCDCCA, 0x3C6250), secondaryText: (0x406251, 0xB6D7C6),
                primary: 0x00645A, button: (0x507221, 0x167049), artwork: (0xB8DB58, 0x32B779)
            )
        case .iris:
            Palette(
                accent: (0x6330AE, 0xD4B7FF), canvas: (0xF9F6FF, 0x191528),
                original: (0xECE3FF, 0x372A54), translated: (0xFFFFFF, 0x28223B),
                outline: (0xDACDEF, 0x574678), secondaryText: (0x615379, 0xCDC1E4),
                primary: 0x5841B8, button: (0xA33089, 0x773ABD), artwork: (0xFF94C2, 0xAE6AF2)
            )
        case .amber:
            Palette(
                accent: (0x8B4208, 0xFFCA81), canvas: (0xFFFAED, 0x211A11),
                original: (0xFFE9BC, 0x49341B), translated: (0xFFFEFA, 0x33271A),
                outline: (0xEAD5AA, 0x69502E), secondaryText: (0x735434, 0xE1C9A7),
                primary: 0xA13F1F, button: (0x956000, 0xAA4E09), artwork: (0xFFDD57, 0xF28A21)
            )
        case .slate:
            Palette(
                accent: (0x283647, 0xE0E9F4), canvas: (0xF5F6F8, 0x101215),
                original: (0xE3E8EF, 0x303640), translated: (0xFFFFFF, 0x1E2229),
                outline: (0xCCD3DD, 0x4B5563), secondaryText: (0x4B5768, 0xC2CBD7),
                primary: 0x293341, button: (0x5D6C80, 0x404D5F), artwork: (0xB5C7D8, 0x74849A)
            )
        }
    }
}
