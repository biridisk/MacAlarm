// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "MacAlarm",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(name: "MacAlarm", path: "Sources/MacAlarm"),
        .testTarget(name: "MacAlarmTests", dependencies: ["MacAlarm"], path: "Tests/MacAlarmTests"),
    ],
    swiftLanguageModes: [.v5]
)
