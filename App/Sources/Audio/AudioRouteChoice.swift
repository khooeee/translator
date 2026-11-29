import AVFAudio
import Foundation

/// Which microphone listens and where translations play while headphones are
/// connected. Without headphones, both are the phone's own.
///
/// iOS can't use a headset's microphone with the phone's speaker, so a
/// headset input always plays through the headset.
struct AudioRouteChoice: Sendable, Equatable {
    enum Input: String, Sendable {
        case builtIn
        case headset
    }

    enum Output: String, Sendable {
        case headphones
        case speaker
    }

    private(set) var input: Input = .builtIn
    private(set) var output: Output = .headphones

    private static let inputKey = "AudioInput"
    private static let outputKey = "AudioOutput"

    init() {}

    init(defaults: UserDefaults) {
        input = defaults.string(forKey: Self.inputKey).flatMap(Input.init(rawValue:)) ?? .builtIn
        output = defaults.string(forKey: Self.outputKey).flatMap(Output.init(rawValue:)) ?? .headphones
        if input == .headset { output = .headphones }
    }

    func save(to defaults: UserDefaults) {
        defaults.set(input.rawValue, forKey: Self.inputKey)
        defaults.set(output.rawValue, forKey: Self.outputKey)
    }

    mutating func select(_ input: Input) {
        self.input = input
        if input == .headset { output = .headphones }
    }

    mutating func select(_ output: Output) {
        self.output = output
        if output == .speaker { input = .builtIn }
    }

    /// The choice as it applies to what's connected now.
    func resolved(for devices: AudioDevices) -> AudioRouteChoice {
        var resolved = AudioRouteChoice()
        resolved.input = devices.headsetMicrophone == nil ? .builtIn : input
        resolved.output = devices.headphones == nil ? .speaker : output
        if resolved.input == .headset { resolved.output = .headphones }
        return resolved
    }

    /// The loudspeaker is the fallback when no headphones are connected.
    ///
    /// Hands-free Bluetooth carries a headset's microphone and sound
    /// together. Without it, Bluetooth headphones play in high quality while
    /// the phone's microphone listens.
    var categoryOptions: AVAudioSession.CategoryOptions {
        switch input {
        case .headset: [.defaultToSpeaker, .allowBluetoothHFP, .allowBluetoothA2DP]
        case .builtIn: [.defaultToSpeaker, .allowBluetoothA2DP]
        }
    }

    /// Whether to move sound off connected headphones to the loudspeaker.
    var overridesToSpeaker: Bool {
        input == .builtIn && output == .speaker
    }
}
