// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "WordLog",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(name: "WordLog", path: "Sources/WordLog")
    ],
    swiftLanguageModes: [.v5]
)
