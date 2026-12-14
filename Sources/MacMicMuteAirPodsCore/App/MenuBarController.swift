import AppKit

public final class MenuBarController: NSObject, NSMenuDelegate {
    public var onToggle: (() -> Void)?
    public var onSettings: (() -> Void)?
    public var onShowSetup: (() -> Void)?
    public var onToggleLogin: (() -> Void)?
    public var onCopyDiagnostics: (() -> Void)?
    public var onSaveLog: (() -> Void)?
    public var onRestartDiscord: (() -> Void)?
    public var onOpenPrivacy: (() -> Void)?

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var model: AppModel?
    private var settings: AppSettings?

    public override init() {
        super.init()
        guard let button = item.button else { return }
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    public func setup(model: AppModel, settings: AppSettings) {
        self.model = model
        self.settings = settings
        refresh()
    }

    public func refresh() {
        guard let model, let settings, let button = item.button else { return }

        let symbol = model.isMuted ? "mic.slash.fill" : "mic.fill"
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: model.statusTitle)
        button.setAccessibilityLabel(model.statusTitle)
        button.setAccessibilityHelp(
            "\(model.statusTitle). Activate to toggle the microphone. "
                + "Keyboard: \(settings.muteHotkey.spokenDescription) toggles from anywhere; "
                + "the context menu (VoiceOver keys or right-click) opens settings.")
        button.contentTintColor = model.micState == .muted ? .systemRed : nil
        button.toolTip = "\(model.statusTitle)\n\(model.isMuted ? "Click to unmute" : "Click to mute") · Right-click for menu"

        if item.menu != nil {
            buildMenu(model: model, settings: settings)
        }
    }

    @objc private func clicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showMenu()
        } else {
            onToggle?()
        }
    }

    private func showMenu() {
        guard let model, let settings else { return }
        buildMenu(model: model, settings: settings)
        item.menu = menu
        item.button?.performClick(nil)
    }

    private let menu = NSMenu()

    public func menuDidClose(_ menu: NSMenu) {
        item.menu = nil
    }

    private func buildMenu(model: AppModel, settings: AppSettings) {
        menu.removeAllItems()
        menu.delegate = self

        addDisabled(model.statusTitle)
        if let usage = model.usageTitle {
            addDisabled(usage)
        }

        if !model.stemGestureActive {
            addDisabled("⚠︎ Stem gesture unavailable")
        }
        if model.permission == .denied {
            addAction("Microphone access denied — Open Settings…", #selector(openPrivacy), symbol: "exclamationmark.triangle")
        }
        addDisabled(model.discordTitle)
        if case .error = model.discordState {
            addAction("Retry Discord connection", #selector(restartDiscord), symbol: "arrow.clockwise")
        }

        menu.addItem(.separator())

        addAction(
            model.isMuted ? "Unmute Microphone" : "Mute Microphone",
            #selector(toggleMute),
            symbol: model.isMuted ? "mic" : "mic.slash",
            key: "m")

        addAction("Settings…", #selector(openSettings), symbol: "gearshape", key: ",")
        addAction("Setup Guide…", #selector(openSetup), symbol: "questionmark.circle")

        let login = addAction("Start at Login", #selector(toggleLogin), symbol: "power")
        login.state = settings.launchAtLogin ? .on : .off

        menu.addItem(.separator())

        addAction("Copy Diagnostics", #selector(copyDiagnostics), symbol: "doc.on.doc")
        addAction("Save Log…", #selector(saveLog), symbol: "square.and.arrow.down")
        addDisabled("\(AppInfo.name) \(AppInfo.version)")

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit \(AppInfo.name)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
    }

    @discardableResult
    private func addAction(
        _ title: String,
        _ selector: Selector,
        symbol: String? = nil,
        key: String = ""
    ) -> NSMenuItem {
        let menuItem = NSMenuItem(title: title, action: selector, keyEquivalent: key)
        menuItem.target = self
        if let symbol {
            menuItem.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        }
        menu.addItem(menuItem)
        return menuItem
    }

    private func addDisabled(_ title: String) {
        let menuItem = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        menuItem.isEnabled = false
        menu.addItem(menuItem)
    }

    @objc private func toggleMute() { onToggle?() }
    @objc private func openSettings() { onSettings?() }
    @objc private func openSetup() { onShowSetup?() }
    @objc private func toggleLogin() { onToggleLogin?() }
    @objc private func copyDiagnostics() { onCopyDiagnostics?() }
    @objc private func saveLog() { onSaveLog?() }
    @objc private func restartDiscord() { onRestartDiscord?() }
    @objc private func openPrivacy() { onOpenPrivacy?() }
}
