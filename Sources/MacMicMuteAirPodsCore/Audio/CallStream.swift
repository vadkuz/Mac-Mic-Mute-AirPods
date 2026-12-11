import Foundation
import CoreAudio

/// Keeps a silent in-process input stream alive while another app is using the
/// mic, so macOS routes the stem-press gesture to MacMicMuteAirPods. Deliberately not a
/// voice-processing AVAudioEngine: VP capture is hosted out-of-process and can
/// leak a phantom "using microphone" state on teardown.
public final class CallStream {
    public var onFailure: (() -> Void)?

    private var keeper: InputStreamKeeper?
    private var lastDevice: AudioDeviceID = kAudioObjectUnknown

    public var isActive: Bool { keeper != nil }

    public init() {}

    public func start() {
        guard keeper == nil else { return }
        let device = MicController.defaultInputDevice()
        lastDevice = device
        keeper = InputStreamKeeper(device: device)
        if keeper != nil {
            Log.audio.info("Input stream started")
        } else {
            Log.audio.error("Failed to start input stream on device \(device)")
            onFailure?()
        }
    }

    public func stop() {
        guard keeper != nil else { return }
        keeper = nil
        Log.audio.info("Input stream stopped")
    }

    public func restart() {
        guard isActive else { return }
        stop()
        start()
    }

    /// Restart only if the device actually changed; used after wake.
    public func restartIfDeviceChanged() {
        guard isActive else { return }
        if MicController.defaultInputDevice() != lastDevice {
            restart()
        }
    }
}
