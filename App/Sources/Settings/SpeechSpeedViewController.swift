import TranslatorCore
import UIKit

/// The rate spoken translations are read at, from slowest to fastest.
final class SpeechSpeedViewController: CanvasListViewController {
    private static let rates: [Double] = [0.5, 0.75, 1, 1.25, 1.5]

    private let preference: SpeechSpeedPreference

    init(preference: SpeechSpeedPreference) {
        self.preference = preference
        super.init()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = SettingsScreen.speed.title
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Speed")
    }

    private static func label(for rate: Double) -> String {
        let number = rate.formatted(.number.locale(AppLanguage.current.locale).precision(.fractionLength(0...2)))
        return "\(number)×"
    }

    private static func spokenLabel(for rate: Double) -> String {
        String(localized: "Speed \(label(for: rate))", bundle: .appLanguage)
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        String(localized: "Applies to the next translation spoken. Below 0.8× the voice may sound less natural.", bundle: .appLanguage)
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        Self.rates.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "Speed", for: indexPath)
        let rate = Self.rates[indexPath.row]
        let isSelected = abs(rate - preference.rate) < 0.001
        var content = UIListContentConfiguration.valueCell()
        content.text = Self.label(for: rate)
        if rate == InworldClient.Configuration.defaultSpeakingRate {
            content.secondaryText = String(localized: "Normal", bundle: .appLanguage)
        }
        cell.contentConfiguration = content
        cell.accessibilityLabel = Self.spokenLabel(for: rate)
        cell.showsSelection(isSelected)
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        preference.select(Self.rates[indexPath.row])
        tableView.deselectRow(at: indexPath, animated: true)
        tableView.reloadData()
        UIAccessibility.announce(Self.spokenLabel(for: Self.rates[indexPath.row]))
    }
}
