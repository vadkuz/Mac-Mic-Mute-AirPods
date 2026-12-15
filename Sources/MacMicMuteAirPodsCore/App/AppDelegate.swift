import AppKit
import AVFAudio
import Carbon.HIToolbox
import Combine
import UniformTypeIdentifiers

public final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings: AppSettings
    private let model: AppModel

    private let mic = MicController()
    private let watcher = MicUsageWatcher()
    private let callStream = CallStream()
    private let statusItem = MenuBarController()
    private let onboardingWindow = OnboardingWindowController()
    private let settingsWindow = SettingsWindowController()
    private var hotKey: HotKey
    private var settingsHotKey: HotKey
    private let crashGuard = CrashGuard()
    private let discord = DiscordRPCClient()

    private var cancellables = Set<AnyCancellable>()
    private var pollTimer: Timer?
    private var pollInFlight = false
    /// Programmatic AVAudioApplication mute changes produce stem-handler
    /// callbacks; ignore those echoes so they don't toggle the mic again.
    private var ignoreStemEventsUntil = Date.distantPast
    private var workspaceObservers: [NSObjectProtocol] = []
    private var terminating = false
    private var streamFailureCount = 0
    private var didShowPermissionAlert = false

    public override init() {
        let settings = AppSettings.shared
        self.settings = settings
        self.model = AppModel(settings: settings)
        hotKey = HotKey(
            keyCode: settings.muteHotkey.keyCode,
            modifiers: settings.muteHotkey.carbonModifiers,
            identifier: 1,
            displayName: settings.muteHotkey.displayString)
        settingsHotKey = HotKey(
            keyCode: settings.settingsHotkey.keyCode,
            modifiers: settings.settingsHotkey.carbonModifiers,
            identifier: 2,
            displayName: settings.settingsHotkey.displayString)
        super.init()
    }

    // MARK: - Launch

    public func applicationDidFinishLaunching(_ notification: Notification) {
        settings.launchAtLogin = LoginItem.isEnabled

        configureCallbacks()
        installMainMenu()
        guard crashGuard.begin(mic: mic) else {
            // Another instance owns the session lock (e.g. binary launched
            // directly, bypassing LaunchServices' single-instance rule).
            DispatchQueue.main.async { NSApp.terminate(nil) }
            return
        }
        crashGuard.installSignalHandlers { [weak self] in
            self?.finish()
            exit(0)
        }

        statusItem.setup(model: model, settings: settings)
        configureSettingsObservers()
        registerStemGesture()
        // On a fresh install the guide explains the permission before macOS
        // shows the system prompt, so we only query the current state here.
        if settings.onboardingCompleted {
            requestMicrophonePermission()
        } else {
            refreshPermissionStatus()
        }

        watcher.ignoredBundleIDsProvider = { [weak settings] in
            settings?.ignoredBundleIDs ?? []
        }
        watcher.start()
        if watcher.othersUsingMic {
            startKeeper()
        }

        configureHotKey(settings.hotkeyEnabled)
        settingsHotKey.register()
        installWorkspaceObservers()
        startPollTimer()
        refreshUI()

        // On a brand-new install the guide drives the Discord authorization,
        // so we don't surprise the user with a modal before they read anything.
        if !settings.onboardingCompleted, settings.storedDiscordToken == nil {
            model.discordState = .disabled
        } else {
            startDiscordIfNeeded()
        }
        showOnboardingIfNeeded()
    }

    public func applicationWillTerminate(_ notification: Notification) {
        finish()
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    public func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    // MARK: - Wiring

    /// A menu-bar-only app still needs a main menu: without one, standard
    /// keyboard shortcuts (⌘Q, ⌘,, Edit commands in text fields) and
    /// VoiceOver menu navigation have nothing to attach to while a window
    /// is key. The app's visible surface stays the status item.
    private func installMainMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "About \(AppInfo.name)", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let settingsItem = appMenu.addItem(withTitle: "Settings…", action: #selector(openSettingsWindow), keyEquivalent: ",")
        settingsItem.target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide \(AppInfo.name)", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        let quitItem = appMenu.addItem(withTitle: "Quit \(AppInfo.name)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quitItem.target = NSApp
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: #selector(UndoManager.undo), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: #selector(UndoManager.redo), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        main.addItem(editItem)

        let windowItem = NSMenuItem(title: "Window", action: nil, keyEquivalent: "")
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        windowItem.submenu = windowMenu
        main.addItem(windowItem)

        NSApp.mainMenu = main
    }

    private func configureCallbacks() {
        statusItem.onToggle = { [weak self] in self?.toggleMute() }
        statusItem.onSettings = { [weak self] in self?.showSettings() }
        statusItem.onShowSetup = { [weak self] in self?.showOnboarding() }
        statusItem.onToggleLogin = { [weak self] in self?.toggleLoginItem() }
        statusItem.onCopyDiagnostics = { [weak self] in self?.copyDiagnostics() }
        statusItem.onSaveLog = { [weak self] in self?.saveLog() }
        statusItem.onRestartDiscord = { [weak self] in self?.restartDiscord() }
        statusItem.onOpenPrivacy = { [weak self] in self?.openPrivacySettings() }

        mic.onDeviceChanged = { [weak self] _ in
            guard let self else { return }
            // A device appearing after an unclean exit completes any pending
            // crash recovery, and the per-app AVAudio state is re-synced (a
            // stale state can swallow the first stem press after a switch).
            self.crashGuard.retryRecovery(mic: self.mic)
            self.callStream.restart()
            self.setInputMutedSilently(self.mic.isMuted)
            self.refreshUI()
        }
        mic.onExternalMuteChange = { [weak self] muted in
            self?.handleExternalMuteChange(muted)
        }

        watcher.onChange = { [weak self] active in
            guard let self else { return }
            if active {
                self.streamFailureCount = 0
                self.startKeeper()
            } else {
                self.callStream.stop()
            }
            self.refreshUI()
        }

        callStream.onStarted = { [weak self] in self?.streamFailureCount = 0 }

        callStream.onFailure = { [weak self] in
            guard let self else { return }
            self.model.lastError = "Could not start the silent input stream"
            self.refreshUI()
            // Bounded backoff: a permanently failing stream (e.g. denied
            // microphone permission) must not retry every 3s for the whole
            // call. The counter resets on the next mic-use activation.
            self.streamFailureCount += 1
            guard self.streamFailureCount <= 5 else { return }
            let delay = min(3.0 * pow(2.0, Double(self.streamFailureCount - 1)), 30.0)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self else { return }
                guard self.watcher.othersUsingMic, !self.callStream.isActive else { return }
                // Counter resets in onStarted once the retry actually
                // installs; checking isActive right after async start()
                // would always read false and never reset.
                self.startKeeper()
            }
        }

        hotKey.onPress = { [weak self] in self?.toggleMute() }
        settingsHotKey.onPress = { [weak self] in self?.showSettings() }

        // VoiceOver announcements: mute can change from the stem, the hotkey,
        // the menu, System Settings or Discord — none of those paths should
        // leave a screen-reader user guessing. Observing the model covers
        // every path exactly once, deduplicated.
        model.$micState
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in
                guard let self else { return }
                self.announceToVoiceOver(self.model.statusTitle + ".")
            }
            .store(in: &cancellables)

        model.$lastError
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] error in
                guard let self, let error else { return }
                self.announceToVoiceOver(error)
            }
            .store(in: &cancellables)

        discord.onStateChange = { [weak self] state in
            guard let self else { return }
            self.model.discordState = state
            if case .connected = state {
                self.model.lastError = nil
                if self.settings.mirrorDiscordMute {
                    self.discord.setMuted(self.mic.isMuted)
                }
            }
            if case .error(let message) = state {
                self.model.lastError = "Discord: \(message)"
            }
            self.refreshUI()
        }
        discord.onVoiceSettingsChanged = { [weak self] mute, deaf in
            guard let self else { return }
            self.model.discordMuted = mute
            self.model.discordDeafened = deaf
            self.refreshUI()
        }
        discord.onMuteChanged = { [weak self] muted in
            guard let self, self.model.discordMuted != muted else { return }
            self.model.discordMuted = muted
            self.syncHardwareFromDiscord()
        }
        discord.onDeafenChanged = { [weak self] deafened in
            guard let self, self.model.discordDeafened != deafened else { return }
            self.model.discordDeafened = deafened
            self.syncHardwareFromDiscord()
        }
        discord.onVoiceConnectionChanged = { [weak self] inVoice in
            guard let self else { return }
            self.model.discordInVoice = inVoice
            self.refreshUI()
        }
        discord.onTokenUpdated = { [weak self] token, refreshToken, expiry in
            self?.settings.storedDiscordToken = token
            self?.settings.storedDiscordRefreshToken = refreshToken
            self?.settings.discordTokenExpiry = expiry
        }
        discord.onTokenInvalid = { [weak self] in
            self?.settings.resetDiscordAuthorization()
        }
    }

    private func configureSettingsObservers() {
        settings.$hotkeyEnabled
            .dropFirst()
            .sink { [weak self] enabled in self?.configureHotKey(enabled) }
            .store(in: &cancellables)

        settings.$muteHotkey
            .dropFirst()
            // @Published emits before the storage is updated, so use the
            // emitted value instead of reading settings.muteHotkey here.
            .sink { [weak self] combination in self?.rebuildMuteHotKey(combination) }
            .store(in: &cancellables)

        settings.$settingsHotkey
            .dropFirst()
            .sink { [weak self] combination in self?.rebuildSettingsHotKey(combination) }
            .store(in: &cancellables)


        settings.$ignoredBundleIDs
            .dropFirst()
            .sink { [weak self] _ in
                self?.watcher.poll()
                self?.refreshUI()
            }
            .store(in: &cancellables)

        settings.$discordEnabled
            .dropFirst()
            .sink { [weak self] enabled in
                guard let self else { return }
                if enabled {
                    self.startDiscordIfNeeded()
                } else {
                    self.discord.stop()
                    self.model.discordState = .disabled
                    self.refreshUI()
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Mute flow

    private func toggleMute() {
        applyMute(!mic.isMuted, playSound: settings.soundFeedback, sendToDiscord: true)
    }

    private func applyMute(_ muted: Bool, playSound: Bool, sendToDiscord: Bool) {
        let changed = mic.isMuted != muted
        mic.setMuted(muted)
        if changed {
            // Never call this from inside the stem-press handler: AVFAudio is
            // already on its AudioSession queue and re-entering deadlocks.
            setInputMutedSilently(muted)
        }
        crashGuard.noteMuted(muted)

        if changed {
            model.lastError = nil
            if playSound {
                muted ? Feedback.playMute() : Feedback.playUnmute()
            }
        }
        refreshUI()

        guard sendToDiscord, model.discordState.isConnected else { return }
        discord.setMuted(muted) { [weak self] error in
            guard let self, let error else { return }
            if case DiscordRPCError.notAuthenticated = error { return }
            self.model.lastError = "Discord: \(error.localizedDescription)"
            self.refreshUI()
        }
        if !muted, settings.undeafenOnUnmute, model.discordDeafened == true {
            discord.setDeafened(false)
        }
    }

    private func handleStemGesture(muted: Bool) {
        // AVFAudio calls the handler for our own setInputMuted calls too, and
        // for the initial state synchronization. Neither is a stem press.
        let localMuted = mic.isMuted
        let suppressed = Date() < ignoreStemEventsUntil
        Log.app.info("Stem gesture event: muted=\(muted) local=\(localMuted) suppressed=\(suppressed)")
        guard Date() >= ignoreStemEventsUntil else { return }
        guard muted != mic.isMuted else { return }
        Log.app.info("Stem gesture: muted=\(muted)")
        applyMute(muted, playSound: settings.soundFeedback, sendToDiscord: true)
    }

    private func handleExternalMuteChange(_ muted: Bool) {
        // Keep AVFAudio's per-app state aligned with the hardware, so the next
        // stem press toggles from the state the user actually sees. This runs on
        // the main queue (CoreAudio/timer), never inside AVFAudio's handler.
        setInputMutedSilently(muted)
        crashGuard.noteMuted(muted)
        refreshUI()

        guard model.discordState.isConnected else { return }
        discord.setMuted(muted) { [weak self] error in
            guard let self, let error else { return }
            if case DiscordRPCError.notAuthenticated = error { return }
            self.model.lastError = "Discord: \(error.localizedDescription)"
            self.refreshUI()
        }
        if !muted, settings.undeafenOnUnmute, model.discordDeafened == true {
            discord.setDeafened(false)
        }
    }

    /// Discord's mute/deafen changed outside MacMicMuteAirPods; mirror it to the hardware.
    private func syncHardwareFromDiscord() {
        refreshUI()
        guard settings.mirrorDiscordMute else { return }
        let effectiveMute = (model.discordMuted ?? false) || (model.discordDeafened ?? false)
        guard mic.isMuted != effectiveMute else { return }

        mic.setMuted(effectiveMute)
        setInputMutedSilently(effectiveMute)
        crashGuard.noteMuted(effectiveMute)
        if settings.soundFeedback {
            effectiveMute ? Feedback.playMute() : Feedback.playUnmute()
        }
        refreshUI()
    }

    private func refreshUI() {
        if let micError = mic.consumeLastError() {
            model.lastError = micError
        }
        model.usingApps = watcher.activeApps
        model.deviceName = mic.deviceName
        model.micState = mic.isMuted ? .muted : .on
        statusItem.refresh()
    }

    /// Posts a VoiceOver announcement. Safe to call on the main queue only;
    /// all mute/error paths above run there.
    private func announceToVoiceOver(_ message: String) {
        let element: AnyObject = (NSApp.mainWindow as AnyObject?) ?? NSApp
        NSAccessibility.post(
            element: element,
            notification: .announcementRequested,
            userInfo: [
                .announcement: message,
                .priority: NSAccessibilityPriorityLevel.high.rawValue
            ])
    }

    // MARK: - Stem gesture and permissions

    private func registerStemGesture() {
        let selector = NSSelectorFromString("privateOptInToStemClickMuting")
        let optedIn: Bool
        if AVAudioApplication.shared.responds(to: selector) {
            _ = AVAudioApplication.shared.perform(selector)
            optedIn = true
            Log.app.info("Opted in to stem-click muting")
        } else {
            optedIn = false
            Log.app.error("privateOptInToStemClickMuting unavailable — stem gesture will show the system banner")
        }

        do {
            try AVAudioApplication.shared.setInputMuteStateChangeHandler { [weak self] muted in
                // Always defer: the handler runs on AVFAudio's AudioSession
                // queue, and re-entering setInputMuted from it traps.
                DispatchQueue.main.async { self?.handleStemGesture(muted: muted) }
                return true
            }
            model.stemGestureActive = optedIn
            setInputMutedSilently(mic.isMuted)
        } catch {
            model.stemGestureActive = false
            model.lastError = "Could not register the stem gesture handler"
            Log.app.error("setInputMuteStateChangeHandler failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Suppresses the stem-handler echo caused by our own mute change.
    private func setInputMutedSilently(_ muted: Bool) {
        ignoreStemEventsUntil = Date().addingTimeInterval(0.3)
        try? AVAudioApplication.shared.setInputMuted(muted)
    }

    /// Reads the current TCC state without prompting.
    private func refreshPermissionStatus() {
        let newPermission: PermissionStatus
        switch AVAudioApplication.shared.recordPermission {
        case .granted: newPermission = .granted
        case .denied: newPermission = .denied
        case .undetermined: newPermission = .unknown
        @unknown default: newPermission = .unknown
        }
        guard newPermission != model.permission else { return }
        let wasDenied = model.permission == .denied
        model.permission = newPermission
        switch newPermission {
        case .denied:
            announceToVoiceOver(
                "Microphone access denied. Enable \(AppInfo.name) in System Settings, Privacy and Security, Microphone.")
        case .granted where wasDenied:
            announceToVoiceOver("Microphone access granted.")
        case .unknown, .granted:
            break
        }
        refreshUI()
    }

    private func requestMicrophonePermission() {
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            model.permission = .granted
        case .denied:
            model.permission = .denied
            refreshUI()
            showPermissionAlertOnce()
        case .undetermined:
            AVAudioApplication.requestRecordPermission { [weak self] granted in
                mainAsync {
                    guard let self else { return }
                    self.model.permission = granted ? .granted : .denied
                    self.refreshUI()
                    if !granted { self.showPermissionAlertOnce() }
                }
            }
        @unknown default:
            model.permission = .unknown
        }
        refreshUI()
    }

    private func showPermissionAlertOnce() {
        guard !didShowPermissionAlert else { return }
        didShowPermissionAlert = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self else { return }
            let alert = NSAlert()
            alert.messageText = "Microphone access is required"
            alert.informativeText = """
            macOS only routes the AirPods stem-press mute gesture to apps that can capture audio.
            \(AppInfo.name) never records or stores audio — it only discards the buffers.

            Enable \(AppInfo.name) in System Settings → Privacy & Security → Microphone, then relaunch.
            """
            alert.addButton(withTitle: "Open System Settings")
            alert.addButton(withTitle: "Later")
            NSApp.activate()
            if alert.runModal() == .alertFirstButtonReturn {
                self.openPrivacySettings()
            }
        }
    }

    private func openPrivacySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    /// Arms the keeper stream unless microphone permission was denied —
    /// without permission the stem gesture cannot be delivered anyway, and
    /// retrying a doomed AUHAL start only churns the failure backoff.
    private func startKeeper() {
        if model.permission == .denied {
            Log.app.info("Microphone permission denied; not arming the keeper stream")
            return
        }
        callStream.start()
    }

    // MARK: - Hotkey

    private func configureHotKey(_ enabled: Bool) {
        guard enabled else {
            hotKey.unregister()
            return
        }
        if !hotKey.register() {
            // Keep the setting enabled: the combination may free up later
            // (registration retries on wake and on combination change).
            model.lastError = "Hotkey \(settings.muteHotkey.displayString) is already in use"
            refreshUI()
        }
    }

    /// The user recorded a new mute combination: swap the Carbon registration.
    private func rebuildMuteHotKey(_ combination: HotkeyCombination) {
        hotKey.unregister()
        hotKey = HotKey(
            keyCode: combination.keyCode,
            modifiers: combination.carbonModifiers,
            identifier: 1,
            displayName: combination.displayString)
        hotKey.onPress = { [weak self] in self?.toggleMute() }
        if settings.hotkeyEnabled {
            configureHotKey(true)
        }
    }

    /// The user recorded a new open-Settings combination.
    private func rebuildSettingsHotKey(_ combination: HotkeyCombination) {
        settingsHotKey.unregister()
        settingsHotKey = HotKey(
            keyCode: combination.keyCode,
            modifiers: combination.carbonModifiers,
            identifier: 2,
            displayName: combination.displayString)
        settingsHotKey.onPress = { [weak self] in self?.showSettings() }
        if !settingsHotKey.register() {
            model.lastError = "Settings hotkey \(settings.settingsHotkey.displayString) is already in use"
            refreshUI()
        }
    }

    // MARK: - Discord

    private func discordCredentials() -> DiscordCredentials {
        DiscordCredentials(
            clientID: settings.discordClientID,
            token: settings.storedDiscordToken,
            refreshToken: settings.storedDiscordRefreshToken,
            tokenExpiry: settings.discordTokenExpiry)
    }

    private func startDiscordIfNeeded() {
        guard settings.discordEnabled else {
            discord.stop()
            model.discordState = .disabled
            refreshUI()
            return
        }
        guard settings.discordConfigured else {
            discord.stop()
            model.discordState = .notConfigured
            refreshUI()
            return
        }
        discord.start(credentials: discordCredentials())
    }

    private func restartDiscord() {
        model.lastError = nil
        settings.discordClientID = settings.discordClientID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard settings.discordEnabled, settings.discordConfigured else {
            startDiscordIfNeeded()
            return
        }
        discord.restart(credentials: discordCredentials())
    }

    private func resetDiscordAuthorization() {
        settings.resetDiscordAuthorization()
        model.discordMuted = nil
        model.discordDeafened = nil
        restartDiscord()
    }

    // MARK: - Onboarding

    private func showOnboardingIfNeeded() {
        guard !settings.onboardingCompleted else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.showOnboarding()
        }
    }

    private func showOnboarding() {
        let actions = OnboardingActions(
            onAllowMicrophone: { [weak self] in self?.requestMicrophonePermission() },
            onOpenMicrophoneSettings: { [weak self] in self?.openPrivacySettings() },
            onConnectDiscord: { [weak self] in
                guard let self else { return }
                self.settings.discordEnabled = true
                self.restartDiscord()
            },
            onOpenDiscordSettings: { [weak self] in
                guard let self else { return }
                self.settings.discordEnabled = true
                self.showSettings()
            },
            onOpenDiscord: { [weak self] runningOnly in self?.openDiscord(runningOnly: runningOnly) },
            onFinish: { [weak self] in self?.finishOnboarding() })
        onboardingWindow.show(settings: settings, model: model, actions: actions)
    }

    private func finishOnboarding() {
        settings.onboardingCompleted = true
        // If Discord was never authorized, don't keep integration enabled and
        // trigger a prompt on the next launch. It can be enabled any time.
        if settings.storedDiscordToken == nil {
            settings.discordEnabled = false
        }
        onboardingWindow.close()
        refreshUI()
    }

    // MARK: - Menu actions

    private func toggleLoginItem() {
        let newValue = !settings.launchAtLogin
        if LoginItem.setEnabled(newValue) {
            settings.launchAtLogin = newValue
            if newValue && LoginItem.requiresApproval {
                model.lastError = "Approve Mac-Mic-Mute-AirPods in System Settings → General → Login Items"
            } else {
                announceToVoiceOver(newValue ? "Start at login on." : "Start at login off.")
            }
        } else {
            model.lastError = "Could not change the login item"
        }
        statusItem.refresh()
    }

    @objc public func openSettingsWindow() {
        showSettings()
    }

    public func toggleMuteFromCLI() {
        toggleMute()
    }

    private func showSettings() {
        let actions = SettingsActions(
            onSaveDiscord: { [weak self] in self?.restartDiscord() },
            onRestartDiscord: { [weak self] in self?.restartDiscord() },
            onResetDiscord: { [weak self] in self?.resetDiscordAuthorization() },
            onToggleMute: { [weak self] in self?.toggleMute() },
            onCopyDiagnostics: { [weak self] in self?.copyDiagnostics() },
            onSaveLog: { [weak self] in self?.saveLog() },
            onOpenPrivacy: { [weak self] in self?.openPrivacySettings() },
            onOpenDiscord: { [weak self] runningOnly in self?.openDiscord(runningOnly: runningOnly) })
        settingsWindow.show(settings: settings, model: model, actions: actions)
    }

    private func openDiscord(runningOnly: Bool) {
        DiscordApp.open(runningOnly: runningOnly)
        // Give Discord a moment to come up, then retry without a manual click.
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            guard let self, self.settings.discordEnabled else { return }
            if case .discordNotRunning = self.model.discordState {
                self.restartDiscord()
            }
        }
    }

    private func copyDiagnostics() {
        let report = Diagnostics.report(model: model, settings: settings)
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(report, forType: .string)
    }

    private func saveLog() {
        // Scanning the unified log store can take a moment; keep it off the
        // main thread. The save panel itself must be shown on main.
        DispatchQueue.global(qos: .utility).async { [weak self] in
            do {
                let text = try Diagnostics.exportLog()
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    let formatter = DateFormatter()
                    formatter.dateFormat = "yyyyMMdd-HHmmss"
                    let panel = NSSavePanel()
                    panel.nameFieldStringValue = "\(AppInfo.name)-log-\(formatter.string(from: Date())).txt"
                    panel.allowedContentTypes = [.plainText]
                    guard panel.runModal() == .OK, let url = panel.url else { return }
                    DispatchQueue.global(qos: .utility).async { [weak self] in
                        do {
                            try text.write(to: url, atomically: true, encoding: .utf8)
                        } catch {
                            DispatchQueue.main.async { [weak self] in
                                self?.model.lastError = "Could not save the log: \(error.localizedDescription)"
                                self?.refreshUI()
                            }
                        }
                    }
                }
            } catch {
                DispatchQueue.main.async { [weak self] in
                    self?.model.lastError = "Could not export the log: \(error.localizedDescription)"
                    self?.refreshUI()
                }
            }
        }
    }

    // MARK: - Lifecycle helpers

    // Polling stays on the main run loop: the CoreAudio listeners are
    // registered on .main and their callbacks drive the keeper stream and the
    // status item. What changes is the cost when idle: the interval backs off
    // (2s -> 5s -> 10s) while nothing changes, resets on any change, and the
    // UI (including the CoreAudio device-name probe in refreshUI) is only
    // rebuilt when the observable state actually changed.
    private var quietPolls = 0

    private struct PollSignature: Equatable {
        var muted: Bool
        var deviceID: AudioDeviceID
        var othersUsingMic: Bool
        var activeApps: [MicUser]
    }

    private func pollSignature() -> PollSignature {
        PollSignature(
            muted: mic.isMuted,
            deviceID: mic.deviceID,
            othersUsingMic: watcher.othersUsingMic,
            activeApps: watcher.activeApps)
    }

    private func startPollTimer() {
        schedulePoll(after: 2)
    }

    private func schedulePoll(after interval: TimeInterval) {
        pollTimer?.invalidate()
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            self?.pollTick()
        }
        timer.tolerance = min(0.5, interval * 0.1)
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    private func pollTick() {
        guard !terminating else { return }
        // Coalesce: a re-entrant tick (HAL callback during the poll) is
        // skipped and retried shortly instead of stacking duplicated work.
        guard !pollInFlight else { schedulePoll(after: 1); return }
        pollInFlight = true
        defer { pollInFlight = false }
        refreshPermissionStatus()
        let before = pollSignature()
        mic.poll()
        watcher.poll()
        if callStream.isActive { callStream.checkSampleRateChanged() }
        if pollSignature() != before {
            quietPolls = 0
            refreshUI()
        } else {
            quietPolls += 1
        }
        let interval: TimeInterval = quietPolls < 3 ? 2 : (quietPolls < 10 ? 5 : 10)
        schedulePoll(after: interval)
    }

    private func installWorkspaceObservers() {
        let center = NSWorkspace.shared.notificationCenter

        workspaceObservers.append(center.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            Log.app.info("Woke from sleep; rebuilding audio listeners")
            self.watcher.restart()
            self.callStream.restart()
            self.mic.reinstallListeners()
            if self.settings.hotkeyEnabled, !self.hotKey.isRegistered {
                self.configureHotKey(true)
            }
            if !self.settingsHotKey.isRegistered {
                _ = self.settingsHotKey.register()
            }
            self.mic.poll()
            self.discord.reconnectIfNeeded()
            self.refreshUI()
        })

        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            workspaceObservers.append(center.addObserver(
                forName: name, object: nil, queue: .main
            ) { [weak self] note in
                guard let self,
                      let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                      let bundleID = app.bundleIdentifier,
                      DiscordApp.bundleIDs.contains(bundleID) else { return }
                self.restartDiscord()
            })
        }
    }

    private func finish() {
        guard !terminating else { return }
        terminating = true
        pollTimer?.invalidate()
        pollTimer = nil
        hotKey.unregister()
        settingsHotKey.unregister()
        watcher.stop()
        callStream.stop()
        discord.stop()
        try? AVAudioApplication.shared.setInputMuted(false)
        crashGuard.cleanExit(mic: mic)
        Log.app.info("\(AppInfo.name) terminated cleanly")
    }
}
