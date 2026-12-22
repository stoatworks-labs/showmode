// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ShowMode",
    platforms: [.macOS(.v13)],
    targets: [
        // Asks for macOS permissions: a verbatim copy of the fleet's shared code (av-launcher).
        .target(
            name: "StoatworksPermissions",
            path: "Sources/StoatworksPermissions",
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("CoreServices"),
                .linkedFramework("Foundation"),
            ]
        ),
        .executableTarget(
            name: "ShowMode",
            dependencies: ["StoatworksPermissions"],
            path: "Sources/ShowMode",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("Carbon"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("CoreMediaIO"),
                .linkedFramework("IOKit"),
                .linkedFramework("SystemConfiguration"),
            ]
        )
    ]
)
