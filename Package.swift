// swift-tools-version: 6.2

import Foundation
import PackageDescription

// CLT-only workarounds: with Command Line Tools (no Xcode), Testing.framework
// lives under the CLT tree and Swift Build handles it incompletely:
// 1. The dependency scanner intermittently omits the resolved TestingMacros
//    plugin from some test-target frontend jobs ("plugin for module
//    'TestingMacros' not found"), so force-load the CLT copy of the plugin.
// 2. The linked test bundle references @rpath/Testing.framework but no rpath
//    covers the CLT frameworks directory, so add one — plus a second rpath for
//    lib_TestingInterop.dylib, which Testing.framework references relative to
//    an Xcode-style layout that does not match the CLT tree.
// Xcode-based environments skip both (the paths do not exist there).
let cltTestingMacrosPlugin =
    "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"
let cltTestingFrameworks =
    "/Library/Developer/CommandLineTools/Library/Developer/Frameworks"
let cltTestingInteropDir =
    "/Library/Developer/CommandLineTools/Library/Developer/usr/lib"
let testSwiftSettings: [SwiftSetting] = FileManager.default.fileExists(atPath: cltTestingMacrosPlugin)
    ? [.unsafeFlags(["-load-plugin-library", cltTestingMacrosPlugin])]
    : []
let testLinkerSettings: [LinkerSetting] = FileManager.default.fileExists(atPath: cltTestingFrameworks)
    ? [.unsafeFlags([
        "-Xlinker", "-rpath", "-Xlinker", cltTestingFrameworks,
        "-Xlinker", "-rpath", "-Xlinker", cltTestingInteropDir
    ])]
    : []

// macOS turns Liquid Glass on only for an app whose executable says it was
// built with the macOS 26 SDK. Command Line Tools write the deployment target
// there instead, so name both: minimum 15.0, SDK 26.0.
// script/verify_release.sh checks the result.
let sdkVersionStamp: [LinkerSetting] = [.unsafeFlags(
    ["-platform_version", "macos", "15.0", "26.0"].flatMap { ["-Xlinker", $0] }
)]

let package = Package(
    name: "MacRemote",
    platforms: [
        // The app is designed for macOS 26 and also runs on macOS 15 (SPEC D111;
        // Views/DesignSystem/Compatibility.swift). It builds on a macOS 27 host
        // against the 26.5 SDK (CLT's 27.0 SDK lacks the SwiftUIMacros plugin —
        // see docs/design).
        .macOS(.v15)
    ],
    products: [
        .executable(name: "MacRemote", targets: ["MacRemote"])
    ],
    targets: [
        .executableTarget(
            name: "MacRemote",
            path: ".",
            exclude: [
                ".git",
                "dist",
                "docs",
                "README.md",
                "AGENTS.md",
                "CONTRIBUTING.md",
                "INSTALL.md",
                "LICENSE",
                "SECURITY.md",
                // Resources/ is listed file by file: the app bundle's own
                // icon/favicon art is copied by script/build_and_run.sh and
                // served from disk, but Resources/ConnectedAppIcons must reach
                // Bundle.module (see resources: below).
                "Resources/AppIcon.icns",
                "Resources/AppIcon.icon",
                "Resources/Assets.car",
                "Resources/Favicon.ico",
                "Resources/Favicon.png",
                "Resources/MacRemoteConnectorIcon.png",
                "Resources/MacRemoteConnectorIcon128.png",
                "Resources/MacRemoteConnectorIcon256.png",
                "Resources/MacRemoteConnectorIcon64.png",
                "script",
                "Tests",
                "Tools",
                // Browser-only MCP Apps conformance harness. Python drives it
                // directly; it is not shipped in the app bundle.
                "Widget/test"
            ],
            sources: [
                "App",
                "Models",
                "Services",
                "Stores",
                "Support",
                "Views"
            ],
            resources: [
                // MCP Apps widget (SEP-1865): one adaptive HTML document,
                // linked to every registered tool, with catalog profiles as
                // optional presentation refinements (see
                // docs/design/MCP-UI-SPEC.md).
                .copy("Widget/MacRemoteWidget.html"),
                // Presentation-only marks for connected apps (D46) plus their
                // licensing record. Copied as a directory so the manifest and
                // the artwork stay together and hashes stay verifiable.
                .copy("Resources/ConnectedAppIcons"),
                // MacRemote's own skill, served over the MCP Skills extension
                // (SPEC D84) as `skill://macremote/SKILL.md`.
                .copy("Resources/Skills")
            ],
            linkerSettings: sdkVersionStamp
        ),
        .testTarget(
            name: "MacRemoteTests",
            dependencies: ["MacRemote"],
            path: "Tests/MacRemoteTests",
            // Scanner fixtures are read via #filePath, not Bundle.module.
            exclude: ["Fixtures"],
            swiftSettings: testSwiftSettings,
            linkerSettings: testLinkerSettings
        )
    ]
)
