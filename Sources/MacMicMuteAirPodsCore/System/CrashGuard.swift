import CoreAudio
import Foundation
import Darwin

/// Leaves a crash marker behind while running. If the next launch finds the
/// marker still present, the previous session died without a clean quit and
/// the microphone is unmuted before anything else happens.
public final class CrashGuard {
    private struct Session: Codable {
        var clean: Bool
        var muted: Bool
    }

    private let url: URL
    private let fm = FileManager.default
    private var signalSources: [DispatchSourceSignal] = []
    private var active = false
    private var lastMuted: Bool?

    public init() {
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(AppInfo.name, isDirectory: true)
        try? fm.createDirectory(at: base, withIntermediateDirectories: true)
        url = base.appendingPathComponent("session.json")
    }

    /// Call once the MicController exists, before the app starts reacting.
    public func begin(mic: MicController) {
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
        if recovered {
            writeSession(muted: mic.isMuted)
        }
        active = true
    }

    public func noteMuted(_ muted: Bool) {
        guard active, muted != lastMuted else { return }
        lastMuted = muted
        writeSession(muted: muted)
    }

    /// Unmute and remove the marker. Safe to call more than once.
    public func cleanExit(mic: MicController) {
        guard active else { return }
        active = false
        if mic.isMuted {
            mic.setMuted(false)
        }
        try? fm.removeItem(at: url)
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

    private func writeSession(muted: Bool) {
        let session = Session(clean: false, muted: muted)
        guard let data = try? JSONEncoder().encode(session) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
