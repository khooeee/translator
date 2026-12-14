import TranslatorCore
import UIKit

/// Builds the voice filters on opening and keeps the Tags submenu in sync while open.
@MainActor
enum VoiceFilterMenu {
    typealias FilterUpdate = (inout VoiceFilter) -> Void
    private static let tagsID = UIMenu.Identifier("voiceFilter.tags")
    private static let allTagsID = UIAction.Identifier("voiceFilter.allTags")
    private static let clearID = UIAction.Identifier("voiceFilter.clear")

    static func makeButton(
        filter: @escaping () -> VoiceFilter,
        voices: @escaping () -> [InworldClient.Voice],
        onChange: @escaping (FilterUpdate) -> Void
    ) -> UIBarButtonItem {
        let button = UIButton(configuration: .plain())
        button.configuration?.image = UIImage(systemName: "line.3.horizontal.decrease.circle")
        button.accessibilityLabel = String(localized: "Filter Voices")
        button.showsMenuAsPrimaryAction = true
        let onTagChange: (FilterUpdate) -> Void = { [weak button] update in
            onChange(update)
            let current = filter()
            // UIKit supplies a mutable copy for each visible level, including the parent.
            button?.contextMenuInteraction?.updateVisibleMenu { menu in
                refreshTagSelection(in: menu, filter: current)
                return menu
            }
        }
        button.menu = UIMenu(children: [
            UIDeferredMenuElement.uncached { completion in
                completion(elements(filter: filter(), voices: voices(), onChange: onChange, onTagChange: onTagChange))
            },
        ])
        return UIBarButtonItem(customView: button)
    }

    private static func tagID(_ tag: String) -> UIAction.Identifier {
        UIAction.Identifier("voiceFilter.tag.\(tag)")
    }

    private static func refreshTagSelection(in menu: UIMenu, filter: VoiceFilter) {
        if menu.identifier == tagsID {
            menu.subtitle = tagSubtitle(filter.tags)
            let selected = filter.tags.isEmpty ? [allTagsID] : Set(filter.tags.map(tagID))
            for case let action as UIAction in menu.children {
                action.state = selected.contains(action.identifier) ? .on : .off
            }
            return
        }
        for child in menu.children {
            if let submenu = child as? UIMenu {
                refreshTagSelection(in: submenu, filter: filter)
            } else if let action = child as? UIAction, action.identifier == clearID {
                action.attributes = filter.isActive ? [] : .hidden
            }
        }
    }

    private static func elements(
        filter: VoiceFilter,
        voices: [InworldClient.Voice],
        onChange: @escaping (FilterUpdate) -> Void,
        onTagChange: @escaping (FilterUpdate) -> Void
    ) -> [UIMenuElement] {
        let clear = UIAction(
            title: String(localized: "Clear Filters"),
            image: UIImage(systemName: "xmark.circle"),
            identifier: clearID,
            attributes: filter.isActive ? [] : .hidden
        ) { _ in onChange { $0.clear() } }
        return [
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
            tagMenu(filter: filter, voices: voices, onChange: onTagChange),
            UIMenu(options: .displayInline, children: [clear]),
        ]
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

    private static func tagMenu(
        filter: VoiceFilter,
        voices: [InworldClient.Voice],
        onChange: @escaping (FilterUpdate) -> Void
    ) -> UIMenu {
        let tags = Set(voices.flatMap { $0.tags ?? [] }).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        let all = UIAction(title: String(localized: "All"), identifier: allTagsID, attributes: .keepsMenuPresented) { _ in
            onChange { $0.tags = [] }
        }
        let options = tags.map { tag in
            UIAction(title: tag, identifier: tagID(tag), attributes: .keepsMenuPresented) { _ in
                onChange { $0.tags.formSymmetricDifference([tag]) }
            }
        }
        let menu = UIMenu(
            title: String(localized: "Tags"),
            image: UIImage(systemName: "tag"),
            identifier: tagsID,
            children: [all] + options
        )
        refreshTagSelection(in: menu, filter: filter)
        return menu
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

    private static func submenu(_ title: String, icon: String, options: [UIAction]) -> UIMenu {
        let menu = UIMenu(title: title, image: UIImage(systemName: icon), options: .singleSelection, children: options)
        menu.subtitle = options.first { $0.state == .on }?.title
        return menu
    }

    private static func option(_ title: String, isOn: Bool, select: @escaping () -> Void) -> UIAction {
        UIAction(title: title, state: isOn ? .on : .off) { _ in select() }
    }
}
