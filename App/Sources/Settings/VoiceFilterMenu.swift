import TranslatorCore
import UIKit

/// The voice picker's filter menu. Rebuilt each time it opens, so the language
/// list and checkmarks reflect the catalog and current filter as they are now.
@MainActor
enum VoiceFilterMenu {
    typealias FilterUpdate = (inout VoiceFilter) -> Void

    static func make(
        filter: @escaping () -> VoiceFilter,
        voices: @escaping () -> [InworldClient.Voice],
        onChange: @escaping (FilterUpdate) -> Void
    ) -> UIMenu {
        UIMenu(options: .displayInline, children: [
            UIDeferredMenuElement.uncached { completion in
                completion(elements(filter: filter(), voices: voices(), onChange: onChange))
            },
        ])
    }

    private static func elements(
        filter: VoiceFilter,
        voices: [InworldClient.Voice],
        onChange: @escaping (FilterUpdate) -> Void
    ) -> [UIMenuElement] {
        var children: [UIMenuElement] = [
            submenu(String(localized: "Language"), icon: "globe", options: languageOptions(filter: filter, voices: voices, onChange: onChange)),
            submenu(String(localized: "Gender"), icon: "person", options: valueOptions(
                filter: filter,
                keyPath: \.gender,
                values: [
                    ("male", String(localized: "Male")),
                    ("female", String(localized: "Female")),
                    ("neutral", String(localized: "Neutral")),
                    (VoiceFilter.unspecified, String(localized: "Unspecified")),
                ],
                onChange: onChange
            )),
            submenu(String(localized: "Age"), icon: "person.2", options: valueOptions(
                filter: filter,
                keyPath: \.ageGroup,
                values: [
                    ("young", String(localized: "Young")),
                    ("middle_aged", String(localized: "Middle-Aged")),
                    ("elderly", String(localized: "Elderly")),
                    (VoiceFilter.unspecified, String(localized: "Unspecified")),
                ],
                onChange: onChange
            )),
            submenu(
                String(localized: "Tags"),
                icon: "tag",
                options: tagOptions(filter: filter, voices: voices, onChange: onChange),
                multiSelect: true,
                subtitle: tagSubtitle(filter.tags)
            ),
        ]
        if filter.isActive {
            children.append(UIMenu(options: .displayInline, children: [
                UIAction(title: String(localized: "Clear Filters"), image: UIImage(systemName: "xmark.circle")) { _ in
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
            let order = displayName(for: $0).localizedStandardCompare(displayName(for: $1))
            return order == .orderedSame ? $0 < $1 : order == .orderedAscending
        }
        var options = [option(String(localized: "All Languages"), isOn: filter.languageCode == nil) {
            onChange { $0.languageCode = nil }
        }]
        options += languages.map { code in
            option(displayName(for: code), isOn: filter.languageCode == code) {
                onChange { $0.languageCode = code }
            }
        }
        return options
    }

    private static func tagOptions(
        filter: VoiceFilter,
        voices: [InworldClient.Voice],
        onChange: @escaping (FilterUpdate) -> Void
    ) -> [UIAction] {
        let tags = Set(voices.flatMap { $0.tags ?? [] }).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        var options = [option(String(localized: "All"), isOn: filter.tags.isEmpty, attributes: .keepsMenuPresented) {
            onChange { $0.tags = [] }
        }]
        options += tags.map { tag in
            option(tag, isOn: filter.tags.contains(tag), attributes: .keepsMenuPresented) {
                onChange { $0.tags.formSymmetricDifference([tag]) }
            }
        }
        return options
    }

    private static func tagSubtitle(_ tags: Set<String>) -> String? {
        switch tags.count {
        case 0: nil
        case 1: tags.first
        default: String(localized: "\(tags.count) tags")
        }
    }

    private static func displayName(for languageCode: String) -> String {
        Locale.current.localizedString(forIdentifier: languageCode) ?? languageCode
    }

    private static func valueOptions(
        filter: VoiceFilter,
        keyPath: WritableKeyPath<VoiceFilter, String?>,
        values: [(String, String)],
        onChange: @escaping (FilterUpdate) -> Void
    ) -> [UIAction] {
        var options = [option(String(localized: "All"), isOn: filter[keyPath: keyPath] == nil) {
            onChange { $0[keyPath: keyPath] = nil }
        }]
        options += values.map { value, title in
            option(title, isOn: filter[keyPath: keyPath] == value) {
                onChange { $0[keyPath: keyPath] = value }
            }
        }
        return options
    }

    private static func submenu(
        _ title: String,
        icon: String,
        options: [UIAction],
        multiSelect: Bool = false,
        subtitle: String? = nil
    ) -> UIMenu {
        let menu = UIMenu(
            title: title,
            image: UIImage(systemName: icon),
            options: multiSelect ? [] : .singleSelection,
            children: options
        )
        menu.subtitle = subtitle ?? (multiSelect ? nil : options.first { $0.state == .on }?.title)
        return menu
    }

    private static func option(
        _ title: String,
        isOn: Bool,
        attributes: UIMenuElement.Attributes = [],
        select: @escaping () -> Void
    ) -> UIAction {
        UIAction(title: title, attributes: attributes, state: isOn ? .on : .off) { _ in select() }
    }
}
