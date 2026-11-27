// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "EBikeCompanion",
    platforms: [.iOS(.v16)],
    targets: [
        .executableTarget(
            name: "EBikeCompanion",
            path: "Sources/EBikeCompanion",
            resources: [.process("Resources")]
        )
    ]
)
