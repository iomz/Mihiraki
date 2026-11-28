// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Mihiraki",
    platforms: [.macOS(.v15)],
    targets: [
        // System libarchive (ships with macOS; the SDK has the .tbd but no headers).
        .systemLibrary(name: "CArchive", path: "Sources/CArchive"),
        // UI-free logic: archive extraction, page ordering, spread navigation.
        .target(name: "MihirakiCore", dependencies: ["CArchive"]),
        .executableTarget(name: "Mihiraki", dependencies: ["MihirakiCore"]),
        .testTarget(name: "MihirakiCoreTests", dependencies: ["MihirakiCore"]),
    ]
)
