import AVFAudio

extension Notification {
    /// Why an `AVAudioSession.routeChangeNotification` was posted.
    var routeChangeReason: AVAudioSession.RouteChangeReason? {
        (userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
    }
}
