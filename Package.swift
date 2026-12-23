// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Freno",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "FrenoCore"),
        .executableTarget(name: "Freno", dependencies: ["FrenoCore"]),
        .executableTarget(name: "FrenoIconos", dependencies: ["FrenoCore"]),
        .testTarget(name: "FrenoCoreTests", dependencies: ["FrenoCore"]),
    ]
)
