import Carbon.HIToolbox

/// Global hotkey (⌥⌘M) backed by Carbon, so it needs no Accessibility grant.
public final class HotKey {
    public var onPress: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var registered = false

    private let signature: OSType = 0x4D43504C // 'MCPL'
    private let identifier: UInt32 = 1

    public init() {}

    @discardableResult
    public func register() -> Bool {
        guard !registered else { return true }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed))

        let userData = Unmanaged.passUnretained(self).toOpaque()
        let callback: EventHandlerUPP = { _, _, userData in
            guard let userData else { return noErr }
            let hotKey = Unmanaged<HotKey>.fromOpaque(userData).takeUnretainedValue()
            hotKey.onPress?()
            return noErr
        }

        guard InstallEventHandler(
            GetApplicationEventTarget(), callback, 1, &eventType, userData, &handlerRef) == noErr
        else {
            Log.app.error("Hotkey: InstallEventHandler failed")
            return false
        }

        let hotKeyID = EventHotKeyID(signature: signature, id: identifier)
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_M),
            UInt32(cmdKey | optionKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef)

        guard status == noErr, hotKeyRef != nil else {
            Log.app.error("Hotkey: RegisterEventHotKey failed (\(status))")
            if let handlerRef {
                RemoveEventHandler(handlerRef)
                self.handlerRef = nil
            }
            return false
        }

        registered = true
        Log.app.info("Registered global hotkey ⌥⌘M")
        return true
    }

    public func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let handlerRef {
            RemoveEventHandler(handlerRef)
            self.handlerRef = nil
        }
        registered = false
    }

    deinit {
        unregister()
    }
}
