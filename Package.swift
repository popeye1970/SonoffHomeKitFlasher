// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SonoffHomeKitFlasher",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "SonoffHomeKitFlasher",
            path: "Sources/SonoffHomeKitFlasher"
        )
    ]
)
