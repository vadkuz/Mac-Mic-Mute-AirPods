import AppKit
import SwiftUI

public final class SettingsWindowController {
    private var window: NSWindow?

    public init() {}

    public func show(settings: AppSettings, model: AppModel, actions: SettingsActions) {
        if let window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let root = SettingsView(settings: settings, model: model, actions: actions)
        let hosting = NSHostingView(rootView: root)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 660, height: 580),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false)
        // Keep the window at least tall enough for the General tab to fit
        // without scrolling (the hotkey rows made it outgrow 500pt).
        window.minSize = NSSize(width: 660, height: 608)
        window.title = "\(AppInfo.name) Settings"
        window.contentView = hosting
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.window = window
    }
}
