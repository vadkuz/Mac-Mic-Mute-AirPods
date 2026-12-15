import CoreAudio
import Foundation

/// Mutes the default input device at the CoreAudio hardware level. Every app
/// capturing the mic then receives silence. Falls back to zeroing input volume
/// on devices that expose no mute control.
public final class MicController {
    public private(set) var isMuted = false
    public private(set) var deviceID: AudioDeviceID = kAudioObjectUnknown

    /// Default input device changed (AirPods connected, headset unplugged...).
    public var onDeviceChanged: ((AudioDeviceID) -> Void)?
    /// Mute state was changed outside the app (System Settings, Control Center).
    public var onExternalMuteChange: ((Bool) -> Void)?

    private let log = Log.audio
    private var savedVolumes: [AudioObjectPropertyElement: Float32] = [:]
    private var muteListener: AudioObjectPropertyListenerBlock?
    private var deviceListener: AudioObjectPropertyListenerBlock?
    /// AirPods report the old mute value for a moment after a write. Ignore
    /// listener/poll echoes in that window, or the state flips back and forth.
    private var lastLocalChange: Date?
    private var lastLocalMuted = false
    /// Element probing (HasProperty/IsPropertySettable per element) is static
    /// for a given device; cache it and drop it when the device changes,
    /// instead of re-probing on every 2-second poll.
    private var elementsCache: [AudioObjectPropertySelector: [AudioObjectPropertyElement]] = [:]
    private var elementsCacheDeviceID: AudioDeviceID = kAudioObjectUnknown
    /// Device names are static per device; cache keyed by deviceID instead of
    /// an IPC read on every UI refresh.
    private var cachedDeviceName: String?
    private var cachedNameDeviceID: AudioDeviceID = kAudioObjectUnknown
    /// Last user-visible failure (e.g. device exposes no mute/volume control),
    /// consumed by the UI layer so failures are not silent log lines only.
    public private(set) var lastError: String?

    public init() {
        deviceID = Self.defaultInputDevice()
        isMuted = readHardwareMuted()
        installDefaultDeviceListener()
        installMuteListener()
    }

    public func setMuted(_ muted: Bool) {
        guard deviceID != kAudioObjectUnknown else { return }
        lastLocalChange = Date()
        lastLocalMuted = muted
        let muteElements = elements(supporting: kAudioDevicePropertyMute)
        if !muteElements.isEmpty {
            var value: UInt32 = muted ? 1 : 0
            var anyFailed = false
            for element in muteElements {
                var address = Self.inputAddress(kAudioDevicePropertyMute, element: element)
                let status = AudioObjectSetPropertyData(
                    deviceID, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value)
                if status != noErr {
                    anyFailed = true
                    log.error("Failed to set mute on element \(element): \(status)")
                }
            }
            if anyFailed {
                lastError = "Could not change the input device mute state"
            }
        } else {
            setVolumeFallback(muted: muted)
        }
        isMuted = muted
    }

    /// Returns and clears the last surfaced error, if any.
    public func consumeLastError() -> String? {
        defer { lastError = nil }
        return lastError
    }

    @discardableResult
    public func toggle() -> Bool {
        setMuted(!isMuted)
        return isMuted
    }

    /// Safety net for listeners that macOS silently invalidates.
    public func poll() {
        handleDefaultDeviceChange()
        guard !isRecentLocalChange else {
            isMuted = lastLocalMuted
            return
        }
        let hardware = readHardwareMuted()
        if hardware != isMuted {
            log.debug("Mute poll: hardware=\(hardware) local=\(self.isMuted)")
            isMuted = hardware
            onExternalMuteChange?(hardware)
        }
    }

    public var deviceName: String? {
        if cachedNameDeviceID != deviceID {
            cachedNameDeviceID = deviceID
            cachedDeviceName = Self.deviceName(deviceID)
        }
        return cachedDeviceName
    }

    /// Current nominal sample rate of an input device, if readable.
    public static func nominalSampleRate(of device: AudioDeviceID) -> Float64? {
        guard device != kAudioObjectUnknown else { return nil }
        var address = inputAddress(kAudioDevicePropertyNominalSampleRate, element: kAudioObjectPropertyElementMain)
        var rate: Float64 = 0
        var size = UInt32(MemoryLayout<Float64>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &rate) == noErr else { return nil }
        return rate
    }

    /// Reinstalls the mute listener after wake: HAL listeners can be
    /// silently invalidated across sleep, and the 2-10s poll alone would
    /// leave external mute changes unnoticed until the next tick.
    public func reinstallMuteListener() {
        removeMuteListener()
        installMuteListener()
    }

    /// Wake recovery for both listeners: HAL can silently drop either one
    /// across sleep, including the default-device-change listener.
    public func reinstallListeners() {
        removeDefaultDeviceListener()
        installDefaultDeviceListener()
        removeMuteListener()
        installMuteListener()
    }

    // MARK: - Volume fallback

    private func setVolumeFallback(muted: Bool) {
        let volumeElements = elements(supporting: kAudioDevicePropertyVolumeScalar)
        guard !volumeElements.isEmpty else {
            log.error("Device \(self.deviceID) has neither mute nor volume control")
            lastError = "This input device exposes no mute or volume control"
            return
        }
        for element in volumeElements {
            var address = Self.inputAddress(kAudioDevicePropertyVolumeScalar, element: element)
            if muted {
                var current: Float32 = 1
                var size = UInt32(MemoryLayout<Float32>.size)
                if AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &current) == noErr {
                    savedVolumes[element] = current
                }
                var zero: Float32 = 0
                AudioObjectSetPropertyData(deviceID, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &zero)
            } else {
                var restored = savedVolumes[element] ?? 1
                if restored == 0 { restored = 1 }
                AudioObjectSetPropertyData(deviceID, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &restored)
            }
        }
        if !muted { savedVolumes.removeAll() }
    }

    // MARK: - Hardware state

    private func readHardwareMuted() -> Bool {
        guard deviceID != kAudioObjectUnknown else { return false }
        let muteElements = elements(supporting: kAudioDevicePropertyMute)
        if !muteElements.isEmpty {
            return muteElements.contains { element in
                var address = Self.inputAddress(kAudioDevicePropertyMute, element: element)
                var value: UInt32 = 0
                var size = UInt32(MemoryLayout<UInt32>.size)
                return AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &value) == noErr
                    && value != 0
            }
        }
        let volumeElements = elements(supporting: kAudioDevicePropertyVolumeScalar)
        guard !volumeElements.isEmpty else { return false }
        return volumeElements.allSatisfy { element in
            var address = Self.inputAddress(kAudioDevicePropertyVolumeScalar, element: element)
            var value: Float32 = 1
            var size = UInt32(MemoryLayout<Float32>.size)
            return AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &value) == noErr
                && value == 0
        }
    }

    /// Elements (main, then channels 1-2) on which the device exposes a settable property.
    private func elements(supporting selector: AudioObjectPropertySelector) -> [AudioObjectPropertyElement] {
        guard deviceID != kAudioObjectUnknown else { return [] }
        if elementsCacheDeviceID != deviceID {
            elementsCacheDeviceID = deviceID
            elementsCache.removeAll()
        }
        if let cached = elementsCache[selector] { return cached }

        let candidates: [AudioObjectPropertyElement] = [kAudioObjectPropertyElementMain, 1, 2]
        var result: [AudioObjectPropertyElement] = []
        for element in candidates {
            var address = Self.inputAddress(selector, element: element)
            var settable = DarwinBoolean(false)
            if AudioObjectHasProperty(deviceID, &address),
               AudioObjectIsPropertySettable(deviceID, &address, &settable) == noErr,
               settable.boolValue {
                if element == kAudioObjectPropertyElementMain {
                    elementsCache[selector] = [element]
                    return [element]
                }
                result.append(element)
            }
        }
        elementsCache[selector] = result
        return result
    }

    // MARK: - Listeners

    private func installDefaultDeviceListener() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            self?.handleDefaultDeviceChange()
        }
        if AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject), &address, .main, block) == noErr {
            deviceListener = block
        }
    }

    private func removeDefaultDeviceListener() {
        guard let block = deviceListener else { return }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        AudioObjectRemovePropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject), &address, .main, block)
        deviceListener = nil
    }

    private func handleDefaultDeviceChange() {
        let newDevice = Self.defaultInputDevice()
        guard newDevice != deviceID else { return }
        removeMuteListener()
        deviceID = newDevice
        savedVolumes.removeAll()
        log.info("Default input device changed to \(newDevice)")
        // Preserve intent across device switches.
        if isMuted {
            setMuted(true)
        } else {
            isMuted = readHardwareMuted()
        }
        installMuteListener()
        onDeviceChanged?(newDevice)
    }

    private func installMuteListener() {
        guard deviceID != kAudioObjectUnknown else { return }
        var address = Self.inputAddress(kAudioDevicePropertyMute, element: kAudioObjectPropertyElementWildcard)
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            guard let self else { return }
            guard !self.isRecentLocalChange else {
                self.isMuted = self.lastLocalMuted
                return
            }
            let hardware = self.readHardwareMuted()
            if hardware != self.isMuted {
                self.log.debug("Mute listener: hardware=\(hardware) local=\(self.isMuted)")
                self.isMuted = hardware
                self.onExternalMuteChange?(hardware)
            }
        }
        if AudioObjectAddPropertyListenerBlock(deviceID, &address, .main, block) == noErr {
            muteListener = block
        }
    }

    private var isRecentLocalChange: Bool {
        guard let lastLocalChange else { return false }
        return Date().timeIntervalSince(lastLocalChange) < 0.6
    }

    private func removeMuteListener() {
        guard let block = muteListener, deviceID != kAudioObjectUnknown else { return }
        var address = Self.inputAddress(kAudioDevicePropertyMute, element: kAudioObjectPropertyElementWildcard)
        AudioObjectRemovePropertyListenerBlock(deviceID, &address, .main, block)
        muteListener = nil
    }

    // MARK: - Helpers

    private static func inputAddress(
        _ selector: AudioObjectPropertySelector,
        element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: element)
    }

    public static func defaultInputDevice() -> AudioDeviceID {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var device = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device)
        return device
    }

    public static func deviceName(_ device: AudioDeviceID) -> String? {
        guard device != kAudioObjectUnknown else { return nil }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &name) == noErr,
              let name else { return nil }
        return name.takeRetainedValue() as String
    }

    public static func defaultInputDeviceName() -> String? {
        deviceName(defaultInputDevice())
    }
}
