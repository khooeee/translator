import AVFAudio

enum PlaybackRoute {
    static func allowsListening(voiceProcessingEnabled: Bool) -> Bool {
        let route = AVAudioSession.sharedInstance().currentRoute
        let handsFreeInput = route.inputs.first { $0.portType == .bluetoothHFP }
        let usesBuiltInMic = route.inputs.count == 1 && route.inputs.first?.portType == .builtInMic

        // Every active output must qualify. Bluetooth headphones playing while
        // the phone's microphone listens could be a speaker, so they need echo
        // cancellation like the loudspeaker.
        return !route.outputs.isEmpty && route.outputs.allSatisfy { output in
            switch output.portType {
            case .builtInSpeaker, .bluetoothA2DP, .bluetoothLE:
                return voiceProcessingEnabled && usesBuiltInMic
            case .headphones:
                return true
            case .bluetoothHFP:
                guard let handsFreeInput else { return false }
                return output.hasHardwareVoiceCallProcessing || handsFreeInput.hasHardwareVoiceCallProcessing
            default:
                return false
            }
        }
    }

    /// The current input and output ports, for logs.
    static var summary: String {
        let route = AVAudioSession.sharedInstance().currentRoute
        let inputs = route.inputs.map(\.portType.rawValue).joined(separator: ",")
        let outputs = route.outputs.map(\.portType.rawValue).joined(separator: ",")
        return "in [\(inputs)] out [\(outputs)]"
    }
}
