import AppKit
import SwiftUI

public struct OnboardingActions {
    public var onAllowMicrophone: () -> Void
    public var onOpenMicrophoneSettings: () -> Void
    public var onConnectDiscord: () -> Void
    public var onOpenDiscordSettings: () -> Void
    public var onOpenDiscord: (_ runningOnly: Bool) -> Void
    public var onFinish: () -> Void

    public init(
        onAllowMicrophone: @escaping () -> Void,
        onOpenMicrophoneSettings: @escaping () -> Void,
        onConnectDiscord: @escaping () -> Void,
        onOpenDiscordSettings: @escaping () -> Void,
        onOpenDiscord: @escaping (_ runningOnly: Bool) -> Void,
        onFinish: @escaping () -> Void
    ) {
        self.onAllowMicrophone = onAllowMicrophone
        self.onOpenMicrophoneSettings = onOpenMicrophoneSettings
        self.onConnectDiscord = onConnectDiscord
        self.onOpenDiscordSettings = onOpenDiscordSettings
        self.onOpenDiscord = onOpenDiscord
        self.onFinish = onFinish
    }
}

/// First-run guide: microphone access, optional Discord sync, and the two ways
/// to mute. Everything is actionable from here so a new user never has to
/// discover the menu bar by accident.
public struct OnboardingView: View {
    @ObservedObject private var settings: AppSettings
    @ObservedObject private var model: AppModel
    private let actions: OnboardingActions

    public init(settings: AppSettings, model: AppModel, actions: OnboardingActions) {
        self.settings = settings
        self.model = model
        self.actions = actions
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    microphoneStep
                    discordStep
                    gestureTip
                }
                .padding(24)
                .padding(.bottom, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            footer
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
        }
        .frame(minWidth: 560, minHeight: 540)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 64, height: 64)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Welcome to \(AppInfo.name)")
                    .font(.title2).bold()
                    .accessibilityAddTraits(.isHeader)
                Text("Squeeze the AirPods stem to mute the microphone everywhere — no matter which app is recording.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Steps

    private var microphoneStep: some View {
        stepCard(
            number: 1,
            title: "Microphone access",
            detail: "macOS only delivers the stem-press gesture to apps that can capture audio. "
                + "\(AppInfo.name) opens a silent tap and discards every buffer — nothing is recorded.",
            status: microphoneStatus,
            statusGood: model.permission == .granted,
            primaryTitle: microphoneButtonTitle
        ) {
            switch model.permission {
            case .granted:
                break
            case .denied:
                actions.onOpenMicrophoneSettings()
            case .unknown:
                actions.onAllowMicrophone()
            }
        }
    }

    private var microphoneStatus: String {
        switch model.permission {
        case .granted: return "Granted"
        case .denied: return "Denied"
        case .unknown: return "Waiting for permission"
        }
    }

    private var microphoneButtonTitle: String {
        switch model.permission {
        case .granted: return "Granted"
        case .denied: return "Open System Settings"
        case .unknown: return "Allow Access"
        }
    }

    private var discordStep: some View {
        stepCard(
            number: 2,
            title: "Discord sync (optional)",
            detail: "Keeps Discord's own mute state in step with the hardware mic, "
                + "so other people see the right icon. Discord must be running; no Client Secret is needed.",
            status: model.discordTitle,
            statusGood: model.discordState.isConnected,
            primaryTitle: model.discordState.isConnected ? "Connected" : "Connect Discord",
            secondary: discordSecondary
        ) {
            if model.discordState.isConnected {
                actions.onOpenDiscordSettings()
            } else if settings.discordConfigured {
                actions.onConnectDiscord()
            } else {
                actions.onOpenDiscordSettings()
            }
        }
    }

    /// Opening Discord is the usual first obstacle; offer it right here.
    private var discordSecondary: (title: String, action: () -> Void)? {
        switch model.discordState {
        case .discordNotInstalled:
            return ("Get Discord", { actions.onOpenDiscord(false) })
        case .discordNotRunning:
            return ("Open Discord", { actions.onOpenDiscord(true) })
        default:
            return nil
        }
    }

    private var gestureTip: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                Label("Squeeze the AirPods stem during a call to mute or unmute.", systemImage: "airpods")
                Label("Press \(settings.muteHotkey.displayString) or left-click the menu bar mic to toggle from the Mac.", systemImage: "keyboard")
                Label("Right-click the menu bar icon for settings, diagnostics and quit.", systemImage: "computermouse")
            }
            .font(.callout)
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Text("You can reopen this guide from the menu bar.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            if !model.discordState.isConnected {
                Button("Not Now") {
                    settings.discordEnabled = false
                    actions.onFinish()
                }
            }
            Button("Finish") { actions.onFinish() }
                .keyboardShortcut(.defaultAction)
        }
    }

    // MARK: - Card

    private func stepCard(
        number: Int,
        title: String,
        detail: String,
        status: String,
        statusGood: Bool,
        primaryTitle: String,
        secondary: (title: String, action: () -> Void)? = nil,
        action: @escaping () -> Void
    ) -> some View {
        GroupBox {
            HStack(alignment: .top, spacing: 12) {
                Text("\(number)")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(Color.accentColor))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Text(detail)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Circle()
                            .fill(statusGood ? Color.green : Color.orange)
                            .frame(width: 7, height: 7)
                            .accessibilityHidden(true)
                        Text(status)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 6) {
                    Button(primaryTitle, action: action)
                        .disabled(statusGood)
                    if let secondary, !statusGood {
                        Button(secondary.title, action: secondary.action)
                            .controlSize(.small)
                    }
                }
            }
            .padding(8)
        }
    }
}
