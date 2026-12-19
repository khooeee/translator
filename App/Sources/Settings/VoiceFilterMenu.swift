import TranslatorCore
import UIKit

/// Builds the voice filters from the current catalog and selection each time the menu opens.
@MainActor
enum VoiceFilterMenu {
    typealias FilterUpdate = (inout VoiceFilter) -> Void

    static func makeButton(
        filter: @escaping () -> VoiceFilter,
        voices: @escaping () -> [InworldClient.Voice],
        onChange: @escaping (FilterUpdate) -> Void
    ) -> UIBarButtonItem {
        let menu = UIMenu(children: [
            UIDeferredMenuElement.uncached { completion in
                completion(elements(filter: filter(), voices: voices(), onChange: onChange))
            },
        ])
        let button = UIBarButtonItem(image: UIImage(systemName: "line.3.horizontal.decrease.circle"), menu: menu)
        button.accessibilityLabel = String(localized: "Filter Voices", bundle: .appLanguage)
        return button
    }

    private static func elements(
        filter: VoiceFilter,
        voices: [InworldClient.Voice],
        onChange: @escaping (FilterUpdate) -> Void
    ) -> [UIMenuElement] {
        var children: [UIMenuElement] = [
            submenu(String(localized: "Language", bundle: .appLanguage), icon: "globe", options: languageOptions(filter: filter, voices: voices, onChange: onChange)),
            submenu(String(localized: "Gender", bundle: .appLanguage), icon: "person", options: valueOptions(
                filter: filter,
                keyPath: \.gender,
                values: [
                    ("male", String(localized: "Male", bundle: .appLanguage)),
                    ("female", String(localized: "Female", bundle: .appLanguage)),
                    ("neutral", String(localized: "Neutral", bundle: .appLanguage)),
                    (VoiceFilter.unspecified, String(localized: "Unspecified", bundle: .appLanguage)),
                ],
                onChange: onChange
            )),
            submenu(String(localized: "Age", bundle: .appLanguage), icon: "person.2", options: valueOptions(
                filter: filter,
                keyPath: \.ageGroup,
                values: [
                    ("young", String(localized: "Young", bundle: .appLanguage)),
                    ("middle_aged", String(localized: "Middle-Aged", bundle: .appLanguage)),
                    ("elderly", String(localized: "Elderly", bundle: .appLanguage)),
                    (VoiceFilter.unspecified, String(localized: "Unspecified", bundle: .appLanguage)),
                ],
                onChange: onChange
            )),
        ]
        if filter.isActive {
            children.append(UIMenu(options: .displayInline, children: [
                UIAction(title: String(localized: "Clear Filters", bundle: .appLanguage), image: UIImage(systemName: "xmark.circle")) { _ in
                    onChange { $0.clear() }
                },
            ]))
        }
        return children
    }

    private static func languageOptions(
        filter: VoiceFilter,
        voices: [InworldClient.Voice],
        onChange: @escaping (FilterUpdate) -> Void
    ) -> [UIAction] {
        let codes = Set(voices.compactMap(\.languageCode))
        let languages = codes.sorted {
            let order = displayName(for: $0).compare(displayName(for: $1), locale: AppLanguage.current.locale)
            return order == .orderedSame ? $0 < $1 : order == .orderedAscending
        }
        var options = [option(String(localized: "All Languages", bundle: .appLanguage), isOn: filter.languageCode == nil) {
            onChange { $0.languageCode = nil }
        }]
        options += languages.map { code in
            option(displayName(for: code), isOn: filter.languageCode == code) {
                onChange { $0.languageCode = code }
            }
        }
        return options
    }

    private static func displayName(for languageCode: String) -> String {
        AppLanguage.current.locale.localizedString(forIdentifier: languageCode) ?? languageCode
    }

    private static func valueOptions(
        filter: VoiceFilter,
        keyPath: WritableKeyPath<VoiceFilter, String?>,
        values: [(String, String)],
        onChange: @escaping (FilterUpdate) -> Void
    ) -> [UIAction] {
        var options = [option(String(localized: "All", bundle: .appLanguage), isOn: filter[keyPath: keyPath] == nil) {
            onChange { $0[keyPath: keyPath] = nil }
        }]
        options += values.map { value, title in
            option(title, isOn: filter[keyPath: keyPath] == value) {
                onChange { $0[keyPath: keyPath] = value }
            }
        }
        return options
    }

    private static func submenu(_ title: String, icon: String, options: [UIAction]) -> UIMenu {
        let menu = UIMenu(title: title, image: UIImage(systemName: icon), options: .singleSelection, children: options)
        menu.subtitle = options.first { $0.state == .on }?.title
        return menu
    }

    private static func option(_ title: String, isOn: Bool, select: @escaping () -> Void) -> UIAction {
        UIAction(title: title, state: isOn ? .on : .off) { _ in select() }
    }
}
