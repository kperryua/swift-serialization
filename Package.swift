// swift-tools-version: 6.4
//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//

import PackageDescription
import CompilerPluginSupport

// Embedded Swift: every library target must also build with
// `--toolset Toolsets/Embedded.json` (see .github/workflows/pull_request.yml).

var dependencies: [Package.Dependency] = []

if let useLocalDepsEnv = Context.environment["SWIFTCI_USE_LOCAL_DEPS"], !useLocalDepsEnv.isEmpty {
    let root = useLocalDepsEnv == "1" ? ".." : useLocalDepsEnv
    dependencies += [
        .package(name: "swift-syntax", path: "\(root)/swift-syntax"),
    ]
} else {
    dependencies += [
        .package(url: "https://github.com/swiftlang/swift-syntax", "604.0.0"..<"700.0.0"),
    ]
}

let macroSwiftSettings: [SwiftSetting] = [
    .enableExperimentalFeature("StrictConcurrency"),
    .enableExperimentalFeature("ImportMacroAliases"),
    .enableUpcomingFeature("InferSendableFromCaptures"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .swiftLanguageMode(.v5),
]

let package = Package(
    name: "swift-serialization",
    platforms: [.macOS("27"), .iOS("27"), .tvOS("27"), .watchOS("27"), .visionOS("27")],
    products: [
        .library(name: "Serialization", targets: ["Serialization"]),
        .library(name: "SerializationJSON", targets: ["SerializationJSON"]),
    ],
    dependencies: dependencies,
    targets: [
        .macro(
            name: "SerializationMacros",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
                .product(name: "SwiftDiagnostics", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
            ],
            path: "Sources/SerializationMacros",
            swiftSettings: macroSwiftSettings
        ),
        .target(
            name: "Serialization",
            dependencies: [
                "SerializationMacros",
            ],
            path: "Sources/Serialization",
            swiftSettings: [
                .enableExperimentalFeature("BuiltinModule"),
                .enableExperimentalFeature("Lifetimes"),
                .enableExperimentalFeature("SuppressedAssociatedTypesWithDefaults"),
                .enableUpcomingFeature("MemberImportVisibility"),
            ]
        ),
        .target(
            name: "_SerializationCShims",
            path: "Sources/_SerializationCShims"
        ),
        .target(
            name: "SerializationJSON",
            dependencies: [
                "Serialization",
                "SerializationMacros",
                "_SerializationCShims",
            ],
            path: "Sources/SerializationJSON",
            cSettings: [
                // Exposes strtod_l from glibc and wasi-libc to Swift. JSONDeserializer parses floating-point numbers in the C locale.
                .define("_GNU_SOURCE", .when(platforms: [.linux, .wasi])),
            ],
            swiftSettings: [
                .enableExperimentalFeature("BuiltinModule"),
                .enableExperimentalFeature("Lifetimes"),
                .enableExperimentalFeature("SuppressedAssociatedTypesWithDefaults"),
                .enableUpcomingFeature("MemberImportVisibility"),
            ]
        ),
        .executableTarget(
            name: "SerializationCompileSmokeTest",
            dependencies: ["Serialization", "SerializationJSON"],
            path: "Sources/CompileSmokeTest"
        ),

        // Tests may use Foundation (FoundationEssentials where available) but the library must not.
        // FoundationSupport/ holds temporary copies of the Foundation conformances for Serialization
        // that will live in swift-foundation once the dependency is reversed.
        .testTarget(
            name: "SerializationTests",
            dependencies: [
                "Serialization",
                "SerializationJSON",
            ],
            path: "Tests/SerializationTests",
            resources: [
                .copy("Resources/JSON"),
                .copy("Resources/JSON5"),
            ],
            swiftSettings: [
                .enableExperimentalFeature("Lifetimes"),
                .enableExperimentalFeature("SuppressedAssociatedTypesWithDefaults"),
                .enableUpcomingFeature("MemberImportVisibility"),
                // Apple SDKs only expose Foundation, not FoundationEssentials.
                .define("FOUNDATION_FRAMEWORK", .when(platforms: [.macOS, .iOS, .tvOS, .watchOS, .visionOS])),
            ]
        ),
        .testTarget(
            name: "SerializationMacrosTests",
            dependencies: [
                "SerializationMacros",
                .product(name: "SwiftSyntaxMacrosTestSupport", package: "swift-syntax"),
            ],
            path: "Tests/SerializationMacrosTests",
            swiftSettings: macroSwiftSettings
        ),
    ]
)
