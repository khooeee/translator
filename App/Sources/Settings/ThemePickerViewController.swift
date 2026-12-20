import TranslatorCore
import UIKit

/// Preview the selected preset with the same bubbles used in Converse.
final class ThemePickerViewController: UITableViewController {
    private let preference: ThemePreference
    private let sample = Phrase(
        id: PhraseID(0), sourceText: "Buenos días", sourceState: .final,
        translation: .completed("Good morning"), languageCode: "es", timing: PhraseTiming(startedAt: .now)
    )

    init(preference: ThemePreference) {
        self.preference = preference
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "Theme", bundle: .appLanguage)
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = TranslationTheme.canvas
        tableView.register(PhraseCell.self, forCellReuseIdentifier: PhraseCell.reuseIdentifier)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Theme")
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 2 }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? 1 : ThemePreset.allCases.count
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        section == 0 ? nil : String(localized: "Themes follow your device’s light or dark appearance.", bundle: .appLanguage)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if indexPath.section == 0 {
            let cell = tableView.dequeueReusableCell(withIdentifier: PhraseCell.reuseIdentifier, for: indexPath) as! PhraseCell
            cell.configure(with: sample, isSpeaking: false, spokenWord: nil)
            cell.isUserInteractionEnabled = false
            cell.isAccessibilityElement = false
            cell.accessibilityElementsHidden = true
            return cell
        }

        let cell = tableView.dequeueReusableCell(withIdentifier: "Theme", for: indexPath)
        let preset = ThemePreset.allCases[indexPath.row]
        var content = UIListContentConfiguration.valueCell()
        content.text = preset.title
        content.image = TranslationArtwork.image(for: preset)
        content.imageProperties.maximumSize = CGSize(width: 42, height: 37)
        if preset == .defaultValue {
            content.secondaryText = String(localized: "Default", bundle: .appLanguage)
        }
        cell.contentConfiguration = content
        cell.showsSelection(preset == preference.selected)
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.section == 1 else { return }
        let preset = ThemePreset.allCases[indexPath.row]
        preference.select(preset)
        view.window?.traitOverrides[ThemePreset.self] = preset
        tableView.reconfigureRows(at: ThemePreset.allCases.indices.map { IndexPath(row: $0, section: 1) })
        UIAccessibility.post(notification: .announcement, argument: String(localized: "Theme \(preset.title)", bundle: .appLanguage))
    }
}
