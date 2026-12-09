// swift-tools-version: 5.8
import PackageDescription

let package = Package(
    name: "TabsToTouchBar",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "TabsToTouchBarCore", targets: ["TabsToTouchBarCore"]),
        .executable(name: "TabsToTouchBar", targets: ["TabsToTouchBar"])
    ],
    targets: [
        .target(
            name: "CDFRBridge",
            dependencies: [],
            path: "Sources/CDFRBridge",
            publicHeadersPath: "include",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .unsafeFlags([
                    "-F/System/Library/PrivateFrameworks",
                    "-framework", "DFRFoundation"
                ])
            ]
        ),
        .target(
            name: "TabsToTouchBarCore",
            dependencies: [],
            path: "Sources/TabsToTouchBarCore"
        ),
        .executableTarget(
            name: "TabsToTouchBar",
            dependencies: ["CDFRBridge", "TabsToTouchBarCore"],
            path: "Sources/TabsToTouchBar",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("OSAKit"),
                .linkedFramework("ServiceManagement"),
                .unsafeFlags([
                    "-F/System/Library/PrivateFrameworks",
                    "-framework", "DFRFoundation"
                ])
            ]
        ),
        .testTarget(
            name: "TabsToTouchBarCoreTests",
            dependencies: ["TabsToTouchBarCore"],
            path: "Tests/TabsToTouchBarCoreTests"
        )
    ]
)
