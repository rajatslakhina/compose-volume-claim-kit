// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "ComposeVolumeClaimKit",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
        .tvOS(.v16),
        .watchOS(.v9)
    ],
    products: [
        .library(name: "ComposeVolumeClaimKit", targets: ["ComposeVolumeClaimKit"]),
        .executable(name: "ComposeVolumeClaimDemo", targets: ["ComposeVolumeClaimDemo"])
    ],
    targets: [
        .target(name: "ComposeVolumeClaimKit"),
        .executableTarget(name: "ComposeVolumeClaimDemo", dependencies: ["ComposeVolumeClaimKit"]),
        .testTarget(name: "ComposeVolumeClaimKitTests", dependencies: ["ComposeVolumeClaimKit"])
    ],
    swiftLanguageModes: [.v6]
)
