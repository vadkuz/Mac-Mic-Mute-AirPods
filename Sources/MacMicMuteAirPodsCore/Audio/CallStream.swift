import Foundation
import CoreAudio

/// Keeps a silent in-process input stream alive while another app is using the
/// mic, so macOS routes the stem-press gesture to MacMicMuteAirPods. Deliberately not a
/// voice-processing AVAudioEngine: VP capture is hosted out-of-process and can
/// leak a phantom "using microphone" state on teardown.
///
/// Creation is asynchronous: `AudioUnitInitialize` on the main thread can
/// hitch the UI, so the unit is built on a utility queue and installed on the
/// main queue behind a generation counter (a stop() racing the build wins).
public final class CallStream {
    public var onFailure: (() -> Void)?
    /// Fired on the main queue once a built keeper is actually installed.
    public var onStarted: (() -> Void)?

    private var keeper: InputStreamKeeper?
    private var lastDevice: AudioDeviceID = kAudioObjectUnknown
    private var wantActive = false
    private var starting = false
    private var generation = 0

    public var isActive: Bool { keeper != nil }

    public init() {}

    public func start() {
        guard keeper == nil, !starting else { return }
        wantActive = true
        generation += 1
        let gen = generation
        starting = true
        let device = MicController.defaultInputDevice()
        lastDevice = device
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let newKeeper = InputStreamKeeper(device: device)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                guard gen == self.generation else {
                    // Superseded by a newer stop/start: a stale completion
                    // must not clear the newer build's `starting` flag (that
                    // would let a third build start concurrently), and the
                    // discarded unit is released off the main thread.
                    let discarded = newKeeper
                    DispatchQueue.global(qos: .utility).async { _ = discarded }
                    return
                }
                self.starting = false
                guard self.wantActive else {
                    let discarded = newKeeper
                    DispatchQueue.global(qos: .utility).async { _ = discarded }
                    return
                }
                if let newKeeper {
                    self.keeper = newKeeper
                    Log.audio.info("Input stream started")
                    self.onStarted?()
                } else {
                    Log.audio.error("Failed to start input stream on device \(device)")
                    self.onFailure?()
                }
            }
        }
    }

    public func stop() {
        wantActive = false
        generation += 1
        starting = false
        guard let oldKeeper = keeper else { return }
        keeper = nil
        // Teardown runs AudioUnitUninitialize/Dispose in deinit; keep it off
        // the main thread (stop() is called from main-queue callbacks).
        DispatchQueue.global(qos: .utility).async { _ = oldKeeper }
        Log.audio.info("Input stream stopped")
    }

    public func restart() {
        guard isActive || wantActive else { return }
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

    /// If the device's nominal sample rate changed since the keeper was
    /// created, the AUHAL client format no longer matches and renders can
    /// stall — restart the stream at the new rate. Cheap no-op otherwise.
    public func checkSampleRateChanged() {
        guard let keeper,
              let rate = MicController.nominalSampleRate(of: lastDevice),
              abs(rate - keeper.sampleRate) > 0.5
        else { return }
        Log.audio.info("Input device sample rate changed to \(rate); restarting stream")
        restart()
    }
}
