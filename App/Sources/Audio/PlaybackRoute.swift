import AVFAudio

enum PlaybackRoute {
    static func allowsListening(voiceProcessingEnabled: Bool) -> Bool {
        let route = AVAudioSession.sharedInstance().currentRoute
        let handsFreeInput = route.inputs.first { $0.portType == .bluetoothHFP }
        let usesBuiltInMic = route.inputs.count == 1 && route.inputs.first?.portType == .builtInMic

        // Every active output must qualify. A2DP is also used by speakers;
        // iOS reports the same port type for those and for headphones.
        return !route.outputs.isEmpty && route.outputs.allSatisfy { output in
            switch output.portType {
            case .builtInSpeaker:
                return voiceProcessingEnabled && usesBuiltInMic
            case .headphones, .bluetoothA2DP:
                return true
            case .bluetoothHFP:
                guard let handsFreeInput else { return false }
                return output.hasHardwareVoiceCallProcessing || handsFreeInput.hasHardwareVoiceCallProcessing
            default:
                return false
            }
        }
    }

    /// Whether sound goes to Bluetooth headphones in high quality, with no
    /// microphone of theirs in use.
    static var playsToBluetoothHeadphones: Bool {
        AVAudioSession.sharedInstance().currentRoute.outputs.contains { $0.portType == .bluetoothA2DP }
    }

    /// The current input and output ports, for logs.
    static var summary: String {
        let route = AVAudioSession.sharedInstance().currentRoute
        let inputs = route.inputs.map(\.portType.rawValue).joined(separator: ",")
        let outputs = route.outputs.map(\.portType.rawValue).joined(separator: ",")
        return "in [\(inputs)] out [\(outputs)]"
    }
}
