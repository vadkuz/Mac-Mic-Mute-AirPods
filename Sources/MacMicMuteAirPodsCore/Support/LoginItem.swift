import Foundation
import ServiceManagement

public enum LoginItem {
    public static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// True when registration succeeded but macOS still needs the user to
    /// approve the item in System Settings.
    public static var requiresApproval: Bool {
        SMAppService.mainApp.status == .requiresApproval
    }

    /// SMAppService only works for a bundled app in a stable location.
    @discardableResult
    public static func setEnabled(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else if SMAppService.mainApp.status != .notRegistered {
                // Also unregister a merely pending (.requiresApproval) item,
                // or a later approval would silently launch the app again.
                try SMAppService.mainApp.unregister()
            }
            return true
        } catch {
            Log.settings.error("Login item change failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}
