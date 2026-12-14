import Carbon.HIToolbox

/// Global hotkey (⌥⌘M) backed by Carbon, so it needs no Accessibility grant.
public final class HotKey {
    public var onPress: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var registered = false

    private let signature: OSType = 0x4D43504C // 'MCPL'
    private let identifier: UInt32
    private let keyCode: UInt32
    private let modifiers: UInt32
    private let displayName: String

    public init(
        keyCode: UInt32 = UInt32(kVK_ANSI_M),
        modifiers: UInt32 = UInt32(cmdKey | optionKey),
        identifier: UInt32 = 1,
        displayName: String = "⌥⌘M"
    ) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.identifier = identifier
        self.displayName = displayName
    }

    @discardableResult
    public func register() -> Bool {
        guard !registered else { return true }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed))

        let userData = Unmanaged.passUnretained(self).toOpaque()
        let callback: EventHandlerUPP = { _, event, userData in
            guard let userData, let event else { return noErr }
            let hotKey = Unmanaged<HotKey>.fromOpaque(userData).takeUnretainedValue()
            // Several HotKey instances share one event target; only the
            // instance whose ID matches handles the event, others pass it
            // down the chain so the right handler eventually fires.
            var id = EventHotKeyID()
            let err = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), OSType(0x686B6964) /* 'hkid' */,
                nil, Int(MemoryLayout<EventHotKeyID>.size), nil, &id)
            guard err == noErr, id.signature == hotKey.signature, id.id == hotKey.identifier else {
                return OSStatus(eventNotHandledErr)
            }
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
            keyCode,
            modifiers,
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
        Log.app.info("Registered global hotkey \(self.displayName)")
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
