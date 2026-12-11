// swift-tools-version: 5.9
import PackageDescription
import Foundation

// Command Line Tools ships Swift Testing and its macro plugin, but SwiftPM
// does not add that plugin search path by itself. Add it when it exists; with
// full Xcode the path is already on SwiftPM's list, so this is harmless.
let testingPluginSettings: [SwiftSetting] = {
    let candidates = [
        "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing",
        "/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/host/plugins/testing"
    ]
    guard let path = candidates.first(where: { FileManager.default.fileExists(atPath: $0) }) else {
        return []
    }
    return [.unsafeFlags(["-plugin-path", path])]
}()

let package = Package(
    name: "MacMicMuteAirPods",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "MacMicMuteAirPods", targets: ["MacMicMuteAirPods"]),
        .library(name: "MacMicMuteAirPodsCore", targets: ["MacMicMuteAirPodsCore"])
    ],
    targets: [
        .target(
            name: "MacMicMuteAirPodsCore",
            path: "Sources/MacMicMuteAirPodsCore"
        ),
        .executableTarget(
            name: "MacMicMuteAirPods",
            dependencies: ["MacMicMuteAirPodsCore"],
            path: "Sources/MacMicMuteAirPods"
        ),
        .testTarget(
            name: "MacMicMuteAirPodsTests",
            dependencies: ["MacMicMuteAirPodsCore"],
            path: "Tests/MacMicMuteAirPodsTests",
            swiftSettings: testingPluginSettings
        )
    ]
)
