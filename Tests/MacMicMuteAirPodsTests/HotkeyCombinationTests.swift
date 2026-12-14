import AppKit
import Foundation
import Testing
@testable import MacMicMuteAirPodsCore

@Suite("Hotkey combinations")
struct HotkeyCombinationTests {
    @Test func shippedDefaultsDisplay() {
        #expect(HotkeyCombination.defaultMute.displayString == "⌥⌘M")
        #expect(HotkeyCombination.defaultMute.spokenDescription == "Option-Command-M")
        #expect(HotkeyCombination.defaultSettings.displayString == "⌥⌘S")
        #expect(HotkeyCombination.defaultSettings.spokenDescription == "Option-Command-S")
    }

    @Test func captureConvertsModifiers() {
        let result = HotkeyCombination.capture(keyCode: 40, modifierFlags: [.command, .option])
        guard case .success(let combo) = result else {
            Issue.record("⌥⌘K should be a valid combination")
            return
        }
        #expect(combo.displayString == "⌥⌘K")
        #expect(combo.carbonModifiers == HotkeyCombination.carbonModifiers(from: [.command, .option]))
    }

    @Test func captureKeepsShiftAndControlOrder() {
        let result = HotkeyCombination.capture(keyCode: 31, modifierFlags: [.shift, .control])
        guard case .success(let combo) = result else {
            Issue.record("⌃⇧O should be a valid combination")
            return
        }
        #expect(combo.displayString == "⌃⇧O")
        #expect(combo.spokenDescription == "Control-Shift-O")
    }

    @Test func captureIgnoresCapsLock() {
        let result = HotkeyCombination.capture(keyCode: 40, modifierFlags: [.command, .option, .capsLock])
        guard case .success(let combo) = result else {
            Issue.record("Caps Lock must not leak into the combination")
            return
        }
        #expect(combo.displayString == "⌥⌘K")
    }

    @Test func bareAndShiftOnlyKeysAreRejected() {
        #expect(HotkeyCombination.capture(keyCode: 40, modifierFlags: []).isFailure)
        #expect(HotkeyCombination.capture(keyCode: 40, modifierFlags: [.shift]).isFailure)
    }

    @Test func modifierKeysAreRejected() {
        // Right ⌘ (55) as the main key, even with ⌥ held via the other side.
        #expect(HotkeyCombination.capture(keyCode: 55, modifierFlags: [.command, .option]).isFailure)
        #expect(HotkeyCombination.capture(keyCode: 56, modifierFlags: [.command]).isFailure)
    }

    @Test func macOSReservedCombinationsAreRejected() {
        // Plain ⌘Q / ⌘Space belong to the system; ⌥⌘Q is fine.
        #expect(HotkeyCombination.capture(keyCode: 12, modifierFlags: [.command]).isFailure)
        #expect(HotkeyCombination.capture(keyCode: 49, modifierFlags: [.command]).isFailure)
        #expect(HotkeyCombination.capture(keyCode: 12, modifierFlags: [.command, .option]).isSuccess)
    }

    @Test func mouseButtonNames() {
        #expect(MouseButtonName.name(for: -1) == "None")
        #expect(MouseButtonName.name(for: 1) == "Right button")
        #expect(MouseButtonName.name(for: 2) == "Middle button")
        #expect(MouseButtonName.name(for: 3) == "Button 4")
        #expect(MouseButtonName.name(for: 4) == "Button 5")
    }

    @Test func combinationsPersistInSettings() {
        let suiteName = "HotkeyCombinationTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let secrets = MemorySecretStore()

        let settings = AppSettings(defaults: defaults, secrets: secrets)
        #expect(settings.muteHotkey == .defaultMute)
        #expect(settings.settingsHotkey == .defaultSettings)

        settings.muteHotkey = HotkeyCombination(keyCode: 40, carbonModifiers: 2304) // ⌥⌘K
        settings.settingsHotkey = HotkeyCombination(keyCode: 31, carbonModifiers: 256) // ⌘O

        let reloaded = AppSettings(defaults: defaults, secrets: secrets)
        #expect(reloaded.muteHotkey.displayString == "⌥⌘K")
        #expect(reloaded.settingsHotkey.displayString == "⌘O")

        #expect(settings.muteMouseButton == -1)
        settings.muteMouseButton = 3
        #expect(AppSettings(defaults: defaults, secrets: secrets).muteMouseButton == 3)

        // Installs still on the pre-1.1.1 ⌥⌘, default migrate to ⌥⌘S.
        settings.settingsHotkey = .legacyDefaultSettings
        #expect(AppSettings(defaults: defaults, secrets: secrets).settingsHotkey == .defaultSettings)
    }
}

private extension Result {
    var isFailure: Bool {
        if case .failure = self { return true }
        return false
    }

    var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }
}
