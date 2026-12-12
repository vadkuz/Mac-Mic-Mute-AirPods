import AppKit
import SwiftUI

public final class OnboardingWindowController {
    private var window: NSWindow?

    public init() {}

    public func show(settings: AppSettings, model: AppModel, actions: OnboardingActions) {
        if let window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let root = OnboardingView(settings: settings, model: model, actions: actions)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 540),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false)
        window.title = "Welcome to \(AppInfo.name)"
        window.minSize = NSSize(width: 560, height: 540)
        window.contentView = NSHostingView(rootView: root)
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.window = window
    }

    public func close() {
        window?.close()
        window = nil
    }
}
