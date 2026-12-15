import CoreAudio
import AppKit
import Foundation

public struct MicUser: Identifiable, Equatable, Sendable {
    public let bundleID: String
    public let name: String
    public var id: String { "\(bundleID)#\(name)" }

    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
}

/// Watches CoreAudio's per-process objects to detect when *another* app is
/// capturing from the microphone. MacMicMuteAirPods arms only during real calls, so it
/// never holds the mic open around the clock.
public final class MicUsageWatcher {
    public var onChange: ((Bool) -> Void)?
    public private(set) var othersUsingMic = false
    public private(set) var activeApps: [MicUser] = []
    public var ignoredBundleIDsProvider: () -> Set<String> = { [] }

    private let log = Log.watcher
    private var processListeners: [AudioObjectID: AudioObjectPropertyListenerBlock] = [:]
    private var globalListener: AudioObjectPropertyListenerBlock?
    private var pendingOff: DispatchWorkItem?
    private let offDelay: TimeInterval = 3
    private var started = false
    private var lastSyncAt = Date.distantPast
    private var lastIgnored: Set<String>?
    private var processInfoCache: [pid_t: (bundleID: String, name: String?)] = [:]

    public init() {}

    public func start() {
        guard !started else { return }
        started = true
        var address = Self.globalAddress(kAudioHardwarePropertyProcessObjectList)
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            self?.resync()
        }
        if AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject), &address, .main, block) == noErr {
            globalListener = block
        }
        resync()
    }

    public func stop() {
        started = false
        pendingOff?.cancel()
        pendingOff = nil
        if let globalListener {
            var address = Self.globalAddress(kAudioHardwarePropertyProcessObjectList)
            AudioObjectRemovePropertyListenerBlock(
                AudioObjectID(kAudioObjectSystemObject), &address, .main, globalListener)
            self.globalListener = nil
        }
        for (object, block) in processListeners {
            var address = Self.globalAddress(kAudioProcessPropertyIsRunningInput)
            AudioObjectRemovePropertyListenerBlock(object, &address, .main, block)
        }
        processListeners.removeAll()
    }

    /// Rebuild listeners after sleep/wake, when HAL notifications can die.
    public func restart() {
        stop()
        start()
        resync(force: true)
    }

    /// Called on a timer: HAL listeners can be silently invalidated.
    public func poll() {
        pollsSinceSync += 1
        resync()
    }

    private var cachedObjects: Set<AudioObjectID>?
    private var pollsSinceSync = 0

    private func resync(force: Bool = false) {
        let objects = Self.processObjects()
        let objectSet = Set(objects)

        // Ignore-list changes must apply immediately, not at the next
        // periodic rebuild (which can be a minute away at the slowest poll).
        let ignoreChanged = ignoredBundleIDsProvider() != lastIgnored
        if !force, let cached = cachedObjects, cached == objectSet, !ignoreChanged,
           Date().timeIntervalSince(lastSyncAt) < 30 {
            // Same process set as last time: per-process listeners still
            // track changes. Skip the full re-scan (and its IPC) until the
            // periodic forced rebuild below, which also resurrects any
            // listener the HAL silently dropped.
            return
        }
        let rebuildAll = force || cachedObjects == objectSet
        cachedObjects = objectSet
        pollsSinceSync = 0
        lastSyncAt = Date()
        if rebuildAll {
            for (object, block) in processListeners {
                var address = Self.globalAddress(kAudioProcessPropertyIsRunningInput)
                AudioObjectRemovePropertyListenerBlock(object, &address, .main, block)
            }
            processListeners.removeAll()
            processInfoCache.removeAll()
        }

        for gone in Set(processListeners.keys).subtracting(objects) {
            if let block = processListeners.removeValue(forKey: gone) {
                var address = Self.globalAddress(kAudioProcessPropertyIsRunningInput)
                AudioObjectRemovePropertyListenerBlock(gone, &address, .main, block)
            }
        }
        for object in objects where processListeners[object] == nil {
            let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
                self?.recompute()
            }
            var address = Self.globalAddress(kAudioProcessPropertyIsRunningInput)
            if AudioObjectAddPropertyListenerBlock(object, &address, .main, block) == noErr {
                processListeners[object] = block
            }
        }
        recompute()
    }

    private func recompute() {
        let ignored = ignoredBundleIDsProvider()
        lastIgnored = ignored
        let ownPID = getpid()
        var users: [MicUser] = []
        var seen = Set<String>()

        for object in processListeners.keys {
            guard Self.uint32(of: object, kAudioProcessPropertyIsRunningInput) == 1 else { continue }
            let pid = Self.pid(of: object)
            guard pid != ownPID else { continue }
            let bundleID: String
            let resolvedName: String?
            if let info = processInfoCache[pid] {
                bundleID = info.bundleID
                resolvedName = info.name
            } else {
                bundleID = Self.bundleID(of: object) ?? ""
                resolvedName = NSRunningApplication(processIdentifier: pid)?.localizedName
                processInfoCache[pid] = (bundleID, resolvedName)
            }
            let name = resolvedName ?? (bundleID.isEmpty ? "pid \(pid)" : bundleID)
            // Unbundled CLI processes have no bundle ID to ignore by;
            // matching the displayed name covers them as well.
            guard !ignored.contains(bundleID), !ignored.contains(name) else { continue }
            let key = "\(bundleID)#\(name)"
            guard seen.insert(key).inserted else { continue }
            users.append(MicUser(bundleID: bundleID, name: name))
        }

        activeApps = users.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        let active = !activeApps.isEmpty

        if active {
            pendingOff?.cancel()
            pendingOff = nil
            if !othersUsingMic {
                othersUsingMic = true
                log.info("Mic in use by: \(self.activeApps.map(\.name).joined(separator: ", "), privacy: .public)")
                onChange?(true)
            }
        } else if othersUsingMic, pendingOff == nil {
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.pendingOff = nil
                self.othersUsingMic = false
                self.log.info("No other app is using the mic")
                self.onChange?(false)
            }
            pendingOff = work
            DispatchQueue.main.asyncAfter(deadline: .now() + offDelay, execute: work)
        }
    }

    // MARK: - CoreAudio helpers

    private static func globalAddress(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
    }

    private static func processObjects() -> Set<AudioObjectID> {
        var address = globalAddress(kAudioHardwarePropertyProcessObjectList)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size) == noErr
        else { return [] }
        var objects = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &objects) == noErr
        else { return [] }
        return Set(objects)
    }

    private static func uint32(of object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> UInt32 {
        var address = globalAddress(selector)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr else { return 0 }
        return value
    }

    private static func pid(of object: AudioObjectID) -> pid_t {
        var address = globalAddress(kAudioProcessPropertyPID)
        var value: pid_t = -1
        var size = UInt32(MemoryLayout<pid_t>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr else { return -1 }
        return value
    }

    private static func bundleID(of object: AudioObjectID) -> String? {
        var address = globalAddress(kAudioProcessPropertyBundleID)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr,
              let value else { return nil }
        return value.takeRetainedValue() as String
    }

    deinit {
        stop()
    }
}
