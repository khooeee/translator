import Foundation

/// Whether Converse opens in Face to Face, remembered between launches.
@MainActor
struct FaceToFacePreference {
    let defaults: UserDefaults
    private static let key = "FaceToFace"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isOn: Bool {
        defaults.bool(forKey: Self.key)
    }

    func set(_ isOn: Bool) {
        defaults.set(isOn, forKey: Self.key)
    }
}
