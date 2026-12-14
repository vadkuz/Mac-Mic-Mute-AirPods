import SwiftUI

public struct SettingsActions {
    public var onSaveDiscord: () -> Void
    public var onRestartDiscord: () -> Void
    public var onResetDiscord: () -> Void
    public var onToggleMute: () -> Void
    public var onCopyDiagnostics: () -> Void
    public var onSaveLog: () -> Void
    public var onOpenPrivacy: () -> Void
    public var onOpenDiscord: (_ runningOnly: Bool) -> Void

    public init(
        onSaveDiscord: @escaping () -> Void,
        onRestartDiscord: @escaping () -> Void,
        onResetDiscord: @escaping () -> Void,
        onToggleMute: @escaping () -> Void,
        onCopyDiagnostics: @escaping () -> Void,
        onSaveLog: @escaping () -> Void,
        onOpenPrivacy: @escaping () -> Void,
        onOpenDiscord: @escaping (_ runningOnly: Bool) -> Void
    ) {
        self.onSaveDiscord = onSaveDiscord
        self.onRestartDiscord = onRestartDiscord
        self.onResetDiscord = onResetDiscord
        self.onToggleMute = onToggleMute
        self.onCopyDiagnostics = onCopyDiagnostics
        self.onSaveLog = onSaveLog
        self.onOpenPrivacy = onOpenPrivacy
        self.onOpenDiscord = onOpenDiscord
    }
}

public struct SettingsView: View {
    @ObservedObject private var settings: AppSettings
    @ObservedObject private var model: AppModel
    private let actions: SettingsActions

    @StateObject private var ui = UIState()

    private enum Tab: Hashable {
        case general, ignored, discord, diagnostics
    }

    private enum RecordingTarget: Hashable {
        case mute, settings
    }

    private final class UIState: ObservableObject {
        @Published var selection: Tab = .general
        @Published var newIgnoredID = ""
        @Published var recordingTarget: RecordingTarget?
        @Published var recordingMouse = false
        @Published var hotkeyMessage: String?
        let recorder = HotkeyRecorder()
        let mouseRecorder = MouseButtonRecorder()
    }

    public init(settings: AppSettings, model: AppModel, actions: SettingsActions) {
        self.settings = settings
        self.model = model
        self.actions = actions
    }

    public var body: some View {
        TabView(selection: $ui.selection) {
            general
                .tabItem { Label("General", systemImage: "switch.2") }
                .tag(Tab.general)
            ignored
                .tabItem { Label("Ignored Apps", systemImage: "eye.slash") }
                .tag(Tab.ignored)
            discord
                .tabItem { Label("Discord", systemImage: "bubble.left.and.bubble.right") }
                .tag(Tab.discord)
            diagnostics
                .tabItem { Label("Diagnostics", systemImage: "stethoscope") }
                .tag(Tab.diagnostics)
        }
        .padding(16)
        .frame(minWidth: 660, minHeight: 500)
        .onChange(of: ui.selection) { _, _ in
            if ui.recordingTarget != nil { ui.recorder.cancel() }
            if ui.recordingMouse { ui.mouseRecorder.cancel() }
        }
        .onDisappear {
            ui.recorder.stop()
            ui.mouseRecorder.stop()
        }
    }

    private func toggleMouseRecording() {
        if ui.recordingMouse {
            ui.mouseRecorder.cancel()
            return
        }
        if ui.recordingTarget != nil { ui.recorder.cancel() }
        ui.recordingMouse = true
        ui.hotkeyMessage = nil
        ui.mouseRecorder.start { outcome in
            ui.recordingMouse = false
            switch outcome {
            case .cancelled:
                break
            case .captured(let button):
                settings.muteMouseButton = button
                ui.hotkeyMessage = "Mute microphone (mouse) set to \(MouseButtonName.name(for: button)) — it toggles the mic too."
            }
        }
    }

    private func toggleRecording(_ target: RecordingTarget) {
        if ui.recordingMouse { ui.mouseRecorder.cancel() }
        if ui.recordingTarget == target {
            ui.recorder.cancel()
            return
        }
        ui.recordingTarget = target
        ui.hotkeyMessage = nil
        ui.recorder.start { outcome in
            ui.recordingTarget = nil
            switch outcome {
            case .cancelled:
                break
            case .invalid(let message):
                ui.hotkeyMessage = message
            case .captured(let combination):
                applyRecorded(combination, to: target)
            }
        }
    }

    private func applyRecorded(_ combination: HotkeyCombination, to target: RecordingTarget) {
        switch target {
        case .mute:
            if combination == settings.settingsHotkey {
                ui.hotkeyMessage = "Already used by the Settings hotkey \(combination.displayString)."
            } else {
                settings.muteHotkey = combination
                ui.hotkeyMessage = "Mute hotkey set to \(combination.displayString)."
            }
        case .settings:
            if combination == settings.muteHotkey {
                ui.hotkeyMessage = "Already used by the mute hotkey \(combination.displayString)."
            } else {
                settings.settingsHotkey = combination
                ui.hotkeyMessage = "Settings hotkey set to \(combination.displayString)."
            }
        }
    }

    private func resetHotkey(_ target: RecordingTarget) {
        ui.hotkeyMessage = nil
        switch target {
        case .mute: settings.muteHotkey = .defaultMute
        case .settings: settings.settingsHotkey = .defaultSettings
        }
    }

    private func hotkeyRow(
        title: String,
        combo: HotkeyCombination,
        target: RecordingTarget,
        isDefault: Bool
    ) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(combo.displayString)
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(.secondary)
            Button(ui.recordingTarget == target ? "Press keys… (Esc)" : "Record…") {
                toggleRecording(target)
            }
            .accessibilityLabel("Record a new \(title) hotkey")
            .accessibilityHint("Press a key combination with Command, Option or Control. Escape cancels.")
            Button("Reset") { resetHotkey(target) }
                .disabled(isDefault || ui.recordingTarget != nil)
                .accessibilityLabel("Reset \(title) hotkey to the default")
        }
    }

    // MARK: - General

    private var general: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                statusCard

                GroupBox("Behavior") {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("Start at Login", isOn: Binding(
                            get: { settings.launchAtLogin },
                            set: { newValue in
                                if LoginItem.setEnabled(newValue) {
                                    settings.launchAtLogin = newValue
                                }
                            }
                        ))
                        Toggle("Global hotkey \(settings.muteHotkey.displayString)", isOn: $settings.hotkeyEnabled)
                        hotkeyRow(
                            title: "Mute microphone",
                            combo: settings.muteHotkey,
                            target: .mute,
                            isDefault: settings.muteHotkey == .defaultMute)
                        HStack {
                            Text("Mute microphone (mouse)")
                            Spacer()
                            Text(settings.muteMouseButton >= 1
                                ? MouseButtonName.name(for: settings.muteMouseButton)
                                : "None")
                                .font(.system(.body, design: .monospaced))
                                .foregroundStyle(.secondary)
                            Button(ui.recordingMouse ? "Click a button… (Esc)" : "Record…") {
                                toggleMouseRecording()
                            }
                            .accessibilityLabel("Record a mouse button to toggle the microphone")
                            .accessibilityHint("Then click the mouse button anywhere. Left click or Escape cancels.")
                            if settings.muteMouseButton >= 1 {
                                Button("Clear") {
                                    settings.muteMouseButton = -1
                                    ui.hotkeyMessage = nil
                                }
                                .disabled(ui.recordingMouse)
                                .accessibilityLabel("Clear the mouse button trigger")
                            }
                        }
                        .padding(.leading, 16)
                        hotkeyRow(
                            title: "Open Settings",
                            combo: settings.settingsHotkey,
                            target: .settings,
                            isDefault: settings.settingsHotkey == .defaultSettings)
                        if let hotkeyMessage = ui.hotkeyMessage {
                            Text(hotkeyMessage)
                                .font(.caption)
                                .foregroundStyle(hotkeyMessage.hasSuffix(".") && hotkeyMessage.contains("set to") ? Color.secondary : Color.red)
                        } else {
                            Text("Record needs ⌘, ⌥ or ⌃ with a key. \(settings.settingsHotkey.displayString) opens Settings from anywhere; Esc cancels recording.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if settings.muteMouseButton >= 1 {
                            Text("The mouse button works in every app, like the keyboard hotkey.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Toggle("Sound feedback", isOn: $settings.soundFeedback)
                        Toggle("Mirror Discord mute to system mic", isOn: $settings.mirrorDiscordMute)
                        Toggle("Undeafen when unmuting from AirPods", isOn: $settings.undeafenOnUnmute)
                    }
                    .padding(6)
                }

                HStack {
                    Button(model.isMuted ? "Unmute Now" : "Mute Now") {
                        actions.onToggleMute()
                    }
                    Spacer()
                    Text("Keyboard: \(settings.muteHotkey.displayString) toggles from anywhere.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(4)
        }
    }

    private var statusCard: some View {
        GroupBox("Status") {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    if model.permission == .denied {
                        actions.onOpenPrivacy()
                    } else {
                        actions.onToggleMute()
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: iconName)
                            .font(.title2)
                            .foregroundStyle(model.micState == .muted ? Color.red : Color.primary)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.statusTitle)
                                .font(.headline)
                                .accessibilityAddTraits(.isHeader)
                            Text(model.deviceName ?? "No input device")
                                .font(.caption)
                                .foregroundStyle(.primary)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(model.permission == .denied
                    ? "\(model.statusTitle). Activate to open Microphone settings."
                    : "\(model.statusTitle). Activate to toggle the microphone.")
                .accessibilityHint(model.permission == .denied
                    ? "Opens System Settings, Privacy and Security, Microphone."
                    : "Keyboard shortcut \(settings.muteHotkey.spokenDescription) also toggles.")
                Divider()
                statusRow("Stem gesture", model.stemGestureActive ? "Active" : "Unavailable",
                          good: model.stemGestureActive)
                statusRow("Microphone access", permissionText,
                          good: model.permission == .granted)
                statusRow("Discord", model.discordTitle, good: model.discordState.isConnected)
                if let error = model.lastError {
                    Text(error)
                        .font(.callout)
                        .foregroundStyle(.red)
                }
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var iconName: String {
        model.isMuted ? "mic.slash.fill" : "mic.fill"
    }

    private var permissionText: String {
        switch model.permission {
        case .granted: return "Granted"
        case .denied: return "Denied — click to fix"
        case .unknown: return "Waiting…"
        }
    }

    private func statusRow(_ title: String, _ value: String, good: Bool) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(good ? Color.primary : Color.red)
        }
    }

    // MARK: - Ignored apps

    private var ignored: some View {
      ScrollView {
        VStack(alignment: .leading, spacing: 12) {
            Text("Apps that should not arm \(AppInfo.name)")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text("If you run an auto-recorder, add it here so the two apps don't keep each other's streams alive. The mute itself is hardware-wide, so it still applies to ignored apps.")
                .font(.caption)
                .foregroundStyle(.secondary)

            GroupBox("Currently using the microphone") {
                if model.usingApps.isEmpty {
                    Text("No app is using the microphone right now.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(6)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(model.usingApps) { app in
                            HStack {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(app.name)
                                    Text(app.bundleID)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button(settings.ignoredBundleIDs.contains(app.bundleID) ? "Ignored" : "Ignore") {
                                    settings.ignoredBundleIDs.insert(app.bundleID)
                                }
                                .accessibilityLabel("Ignore \(app.name)")
                                .disabled(app.bundleID.isEmpty || settings.ignoredBundleIDs.contains(app.bundleID))
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    .padding(6)
                }
            }

            GroupBox("Ignored") {
                if settings.ignoredBundleIDs.isEmpty {
                    Text("Nothing ignored.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(6)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(settings.ignoredBundleIDs.sorted(), id: \.self) { id in
                            HStack {
                                Text(id).font(.system(.body, design: .monospaced))
                                Spacer()
                                Button("Remove") { settings.ignoredBundleIDs.remove(id) }
                                .accessibilityLabel("Remove \(id) from ignored apps")
                            }
                        }
                    }
                    .padding(6)
                }
            }

            HStack {
                TextField("com.example.recorder", text: $ui.newIgnoredID)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Bundle identifier to ignore")
                    .accessibilityHint("For example, com.example.recorder")
                Button("Add") {
                    let value = ui.newIgnoredID.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !value.isEmpty else { return }
                    settings.ignoredBundleIDs.insert(value)
                    ui.newIgnoredID = ""
                }
                .accessibilityLabel("Add bundle identifier to ignored apps")
            }
        }
        .padding(4)
      }
    }

    // MARK: - Discord

    /// Explains the one thing the user has to do when Discord isn't connected,
    /// instead of leaving them with a bare status line.
    private var discordHint: some View {
        Group {
            switch model.discordState {
            case .discordNotInstalled:
                HStack(spacing: 8) {
                    Text("Install the Discord desktop app to mirror mute state.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("Get Discord") { actions.onOpenDiscord(false) }
                        .controlSize(.small)
                }
            case .discordNotRunning:
                HStack(spacing: 8) {
                    Text("Discord is installed but not running.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("Open Discord") { actions.onOpenDiscord(true) }
                        .controlSize(.small)
                }
            case .error(let message):
                Text(message).font(.callout).foregroundStyle(.red)
            case .notConfigured:
                Text("Add a Client ID below to enable Discord sync.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .disabled, .connecting, .authorizing, .connected:
                EmptyView()
            }
        }
    }

    private var discord: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                GroupBox("Connection") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Circle()
                                .fill(model.discordState.isConnected ? Color.green : Color.orange)
                                .frame(width: 8, height: 8)
                                .accessibilityHidden(true)
                            Text(model.discordTitle)
                            Spacer()
                            if model.discordInVoice {
                                Text("in voice").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        if let mute = model.discordMuted {
                            Text("Discord mic: \(mute ? "muted" : "unmuted")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        discordHint
                    }
                    .padding(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Discord application") {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("Enable Discord integration", isOn: $settings.discordEnabled)

                        TextField("Client ID", text: $settings.discordClientID)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityLabel("Discord Client ID")
                            .accessibilityHint("Public application identifier. Authorization uses PKCE, so no Client Secret is needed.")

                        HStack {
                            Button("Connect") { actions.onSaveDiscord() }
                            Button("Retry") { actions.onRestartDiscord() }
                            Button("Reset authorization") { actions.onResetDiscord() }
                        }

                        if settings.discordUsesBuiltInClientID {
                            Label("App ID is built in — just press Connect and approve the prompt in Discord.",
                                  systemImage: "checkmark.seal")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("Paste a Discord application Client ID. Authorization uses PKCE, so no Client Secret is needed. The ID is public and stored in your preferences.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Link("Open Discord Developer Portal",
                             destination: URL(string: "https://discord.com/developers/applications")!)
                            .font(.caption)
                    }
                    .padding(6)
                }

                if !settings.discordConfigured {
                    Text("Without Discord integration \(AppInfo.name) still mutes the system microphone everywhere; Discord's own UI just won't show the state.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(4)
        }
    }

    // MARK: - Diagnostics

    private var diagnostics: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView {
                Text(Diagnostics.report(model: model, settings: settings))
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
            }
            .background(Color(nsColor: .textBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 6))

            HStack {
                Button("Copy Report") { actions.onCopyDiagnostics() }
                Button("Save Log…") { actions.onSaveLog() }
                Button("Microphone Settings") { actions.onOpenPrivacy() }
                Spacer()
            }
        }
        .padding(4)
    }
}
