import CoreAudio
import Foundation
import Darwin

/// Leaves a crash marker behind while running. If the next launch finds the
/// marker still present, the previous session died without a clean quit and
/// the microphone is unmuted before anything else happens.
///
/// A `flock` on a dedicated lock file keeps a second instance (even one
/// launched by executing the binary directly, bypassing LaunchServices'
/// LSMultipleInstancesProhibited) from corrupting the marker: the second
/// process fails to acquire the lock and refuses to start. Marker writes are
/// dispatched to a serial queue so mute toggles never block on disk I/O.
public final class CrashGuard {
    private struct Session: Codable {
        var clean: Bool
        var muted: Bool
    }

    private let url: URL
    private let lockURL: URL
    private let fm = FileManager.default
    private let ioQueue = DispatchQueue(label: "com.macmicmuteairpods.crashguard", qos: .utility)
    private var signalSources: [DispatchSourceSignal] = []
    private var active = false
    private var lastMuted: Bool?
    /// True only when launch-time recovery was deferred for lack of a
    /// device. The live session marker also reads clean=false/muted=true,
    /// so recovery must key off this flag, never the marker alone.
    private var deferredRecovery = false
    private var lockFD: Int32 = -1

    public init() {
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(AppInfo.name, isDirectory: true)
        try? fm.createDirectory(at: base, withIntermediateDirectories: true)
        url = base.appendingPathComponent("session.json")
        lockURL = base.appendingPathComponent("session.lock")
    }

    /// Call once the MicController exists, before the app starts reacting.
    /// Returns false when another instance already owns the session lock.
    @discardableResult
    public func begin(mic: MicController) -> Bool {
        lockFD = Darwin.open(lockURL.path, O_RDWR | O_CREAT, 0o600)
        guard lockFD >= 0 else { return true } // cannot lock: proceed unlocked rather than refuse to run
        if flock(lockFD, LOCK_EX | LOCK_NB) != 0 {
            Log.app.warning("Another Mac-Mic-Mute-AirPods instance is already running; refusing to start a duplicate")
            Darwin.close(lockFD)
            lockFD = -1
            return false
        }

        var recovered = true
        if let session = readSession(), !session.clean {
            Log.app.warning("Previous session ended uncleanly (muted=\(session.muted)); recovering")
            if session.muted || mic.isMuted {
                if mic.deviceID == kAudioObjectUnknown {
                    // No input device to unmute yet. Keep the old marker so
                    // the next launch retries recovery instead of silently
                    // forgetting the previous session died muted.
                    recovered = false
                    Log.app.warning("No input device at launch; keeping crash marker for the next launch")
                } else {
                    mic.setMuted(false)
                }
            }
        }
        lastMuted = mic.isMuted
        active = true
        deferredRecovery = !recovered
        if recovered {
            writeSessionNow(muted: mic.isMuted)
        }
        return true
    }

    public func noteMuted(_ muted: Bool) {
        guard active, muted != lastMuted else { return }
        lastMuted = muted
        ioQueue.async { [weak self] in
            self?.writeSessionNow(muted: muted)
        }
    }

    /// If launch-time recovery was deferred because no input device existed,
    /// complete it once a device appears during this session.
    public func retryRecovery(mic: MicController) {
        guard active, deferredRecovery, mic.deviceID != kAudioObjectUnknown else { return }
        deferredRecovery = false
        Log.app.warning("Input device appeared after launch; completing crash recovery unmute")
        mic.setMuted(false)
        ioQueue.async { [weak self] in
            self?.writeSessionNow(muted: false)
        }
    }

    /// Unmute and remove the marker. Safe to call more than once.
    public func cleanExit(mic: MicController) {
        guard active else { return }
        active = false
        deferredRecovery = false
        if mic.isMuted {
            mic.setMuted(false)
        }
        // Drain pending marker writes so they cannot recreate the file
        // after removal, then remove it synchronously.
        ioQueue.sync { }
        try? fm.removeItem(at: url)
        if lockFD >= 0 {
            Darwin.close(lockFD)
            lockFD = -1
        }
    }

    /// SIGTERM/SIGINT are common for command-line launches and `kill`. SIGKILL
    /// cannot be caught; the marker handles that on the next start.
    public func installSignalHandlers(handler: @escaping () -> Void) {
        for sig in [SIGTERM, SIGINT, SIGHUP] {
            signal(sig, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            source.setEventHandler(handler: handler)
            source.resume()
            signalSources.append(source)
        }
    }

    private func readSession() -> Session? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Session.self, from: data)
    }

    private func writeSessionNow(muted: Bool) {
        let session = Session(clean: false, muted: muted)
        guard let data = try? JSONEncoder().encode(session) else { return }
        try? data.write(to: url, options: [.atomic])
    }
}
