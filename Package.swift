// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Mihiraki",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.0"),
    ],
    targets: [
        // System libarchive (ships with macOS; the SDK has the .tbd but no headers).
        .systemLibrary(name: "CArchive", path: "Sources/CArchive"),
        // UI-free logic: archive extraction, page ordering, spread navigation.
        .target(name: "MihirakiCore", dependencies: ["CArchive"]),
        .executableTarget(
            name: "Mihiraki",
            dependencies: ["MihirakiCore", .product(name: "Sparkle", package: "Sparkle")],
            // The app bundle embeds Sparkle.framework in Contents/Frameworks.
            linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]
        ),
        .testTarget(name: "MihirakiCoreTests", dependencies: ["MihirakiCore"]),
    ]
)
