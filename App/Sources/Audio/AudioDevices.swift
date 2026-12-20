import AVFAudio

/// The headset microphone and headphones connected now, by name.
struct AudioDevices: Sendable, Equatable {
    struct Headphones: Sendable, Equatable {
        var name: String
        var isBluetooth: Bool
    }

    var headsetMicrophone: String?
    var headphones: String?

    private static let headphonePorts: Set<AVAudioSession.Port> = [
        .headphones, .bluetoothA2DP, .bluetoothHFP, .bluetoothLE, .usbAudio,
    ]
    private static let bluetoothPorts: Set<AVAudioSession.Port> = [.bluetoothA2DP, .bluetoothHFP, .bluetoothLE]

    /// The headphones in the current route.
    ///
    /// While sound is moved to the loudspeaker, the route no longer shows
    /// them, so the caller passes the ones last seen. Bluetooth headphones
    /// that just connected may be listed as an input before iOS routes
    /// sound to them.
    static func current(in session: AVAudioSession, hiddenHeadphones: Headphones?) -> AudioDevices {
        guard let headphones = headphones(in: session.currentRoute) ?? hiddenHeadphones ?? listedHeadset(in: session) else {
            return AudioDevices()
        }

        // Without hands-free Bluetooth, iOS lists no Bluetooth microphones.
        // Bluetooth headphones nearly always have one, so offer theirs.
        let handsFreeAllowed = session.categoryOptions.contains(.allowBluetoothHFP)
        let listed = session.availableInputs?.first { $0.portType != .builtInMic }?.portName
        let assumed = !handsFreeAllowed && headphones.isBluetooth ? headphones.name : nil
        return AudioDevices(headsetMicrophone: listed ?? assumed, headphones: headphones.name)
    }

    static func headphones(in route: AVAudioSessionRouteDescription) -> Headphones? {
        route.outputs.first { headphonePorts.contains($0.portType) }.map {
            Headphones(name: $0.portName, isBluetooth: bluetoothPorts.contains($0.portType))
        }
    }

    /// A connected Bluetooth headset, from the inputs iOS lists while
    /// hands-free Bluetooth is allowed.
    private static func listedHeadset(in session: AVAudioSession) -> Headphones? {
        session.availableInputs?.first { bluetoothPorts.contains($0.portType) }.map {
            Headphones(name: $0.portName, isBluetooth: true)
        }
    }
}
