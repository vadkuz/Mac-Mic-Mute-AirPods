import AppKit
import MacMicMuteAirPodsCore

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)

let arguments = CommandLine.arguments
if arguments.contains("--settings") {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
        delegate.openSettingsWindow()
    }
}
if arguments.contains("--toggle") {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
        delegate.toggleMuteFromCLI()
    }
}

app.run()
