// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Tacto",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Tacto", targets: ["Tacto"])
    ],
    targets: [
        .executableTarget(
            name: "Tacto",
            path: "Sources/Tacto",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Network"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("EventKit"),
                .linkedFramework("CoreMIDI"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("IOKit"),
                .linkedFramework("CoreImage"),
                .linkedFramework("ApplicationServices")
            ]
        )
    ]
)
