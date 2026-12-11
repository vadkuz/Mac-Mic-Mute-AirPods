import Foundation
import os

public enum AppInfo {
    public static let bundleID = "com.macmicmuteairpods.app"
    public static let name = "Mac-Mic-Mute-AirPods"
    public static let version =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
}

public enum Log {
    public static let subsystem = AppInfo.bundleID
    public static let app = Logger(subsystem: subsystem, category: "App")
    public static let audio = Logger(subsystem: subsystem, category: "Audio")
    public static let watcher = Logger(subsystem: subsystem, category: "MicUsageWatcher")
    public static let discord = Logger(subsystem: subsystem, category: "Discord")
    public static let settings = Logger(subsystem: subsystem, category: "Settings")
}

public func mainAsync(_ block: @escaping () -> Void) {
    if Thread.isMainThread {
        block()
    } else {
        DispatchQueue.main.async(execute: block)
    }
}
