// swift-tools-version: 6.3
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

// MARK: - Package

// Dependency rule (see README):
//   • KERNEL tier — pure-Swift utilities with zero opinion, safe as a
//     universal dep. Currently: `ConcurrencyKernel`.
//     A Kernel MUST NOT depend on any other target.
//   • FOUNDATION tier — building blocks. May depend on Kernels. MUST NOT
//     depend on other Foundations, with two documented exceptions:
//     `AuthFoundation` (needs Network + Persistence) and any
//     future well-justified case.
//   • INTEGRATION tier — everything built on top of one or more Foundations.
//     Two shapes coexist here:
//       – cross-Foundation glue named `<X><Y>` (no `Foundation` suffix),
//         e.g. `RouterAuth`, `RouterPersistence`.
//       – concrete consumers that build on a single Foundation (views,
//         features…), e.g. `DesignComponents`.
//   • DEBUG tier — `*Debug` helpers depending only on the target they instrument.
//
// Folder layout mirrors the tier system:
//   Sources/{Kernel,Foundations,Integrations,Debug}/<TargetName>/
//   Tests/{Kernel,Foundations,Integrations}/<TargetName>Tests/

let package = Package(
    name: "EarendilKit",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v26),
        .macOS(.v26),
        .tvOS(.v26),
        .watchOS(.v26),
        .visionOS(.v26)
    ],
    products: [

        // MARK: Kernel

        .library(name: "ConcurrencyKernel",    targets: ["ConcurrencyKernel"]),
        .library(name: "DomainKernel",         targets: ["DomainKernel"]),
        .library(name: "LoggingKernel",        targets: ["LoggingKernel"]),

        // MARK: Foundations

        .library(name: "DesignFoundation",         targets: ["DesignFoundation"]),
        .library(name: "NetworkFoundation",        targets: ["NetworkFoundation"]),
        .library(name: "PersistenceFoundation",    targets: ["PersistenceFoundation"]),
        .library(name: "AuthFoundation",           targets: ["AuthFoundation"]),
        .library(name: "RouterFoundation",         targets: ["RouterFoundation"]),
        .library(name: "AnalyticsFoundation",      targets: ["AnalyticsFoundation"]),
        .library(name: "ErrorReportingFoundation", targets: ["ErrorReportingFoundation"]),
        .library(name: "FeatureFlagsFoundation",   targets: ["FeatureFlagsFoundation"]),
        .library(name: "PermissionsFoundation",    targets: ["PermissionsFoundation"]),
        .library(name: "SystemPermissionsFoundation", targets: ["SystemPermissionsFoundation"]),
        .library(name: "EntitlementsFoundation",   targets: ["EntitlementsFoundation"]),
        .library(name: "ValidationFoundation",     targets: ["ValidationFoundation"]),
        .library(name: "ConnectivityFoundation",   targets: ["ConnectivityFoundation"]),

        // MARK: Integrations

        .library(name: "RouterAnalytics",          targets: ["RouterAnalytics"]),
        .library(name: "RouterAuth",               targets: ["RouterAuth"]),
        .library(name: "RouterPersistence",        targets: ["RouterPersistence"]),
        .library(name: "RouterPermissions",        targets: ["RouterPermissions"]),
        .library(name: "EntitlementsPermissions",  targets: ["EntitlementsPermissions"]),
        .library(name: "DesignComponents",         targets: ["DesignComponents"]),

        // MARK: Debug

        .library(name: "DesignFoundationDebug",       targets: ["DesignFoundationDebug"]),
        .library(name: "FeatureFlagsFoundationDebug", targets: ["FeatureFlagsFoundationDebug"]),
        .library(name: "RouterFoundationDebug",       targets: ["RouterFoundationDebug"])
    ],
    targets: [

        // MARK: Kernel

        .target(
            name: "ConcurrencyKernel",
            path: "Sources/Kernel/ConcurrencyKernel"
        ),
        .target(
            name: "DomainKernel",
            path: "Sources/Kernel/DomainKernel"
        ),
        .target(
            name: "LoggingKernel",
            path: "Sources/Kernel/LoggingKernel"
        ),

        // MARK: Foundations

        .target(
            name: "DesignFoundation",
            dependencies: ["LoggingKernel"],
            path: "Sources/Foundations/DesignFoundation",
            resources: [.process("Resources")]
        ),
        .target(
            name: "NetworkFoundation",
            dependencies: ["ConcurrencyKernel", "LoggingKernel"],
            path: "Sources/Foundations/NetworkFoundation"
        ),
        .target(
            name: "PersistenceFoundation",
            dependencies: ["LoggingKernel"],
            path: "Sources/Foundations/PersistenceFoundation"
        ),
        .target(
            name: "AuthFoundation",
            dependencies: [
                "NetworkFoundation",
                "PersistenceFoundation",
                "ConcurrencyKernel",
                "LoggingKernel"
            ],
            path: "Sources/Foundations/AuthFoundation"
        ),
        .target(
            name: "RouterFoundation",
            dependencies: ["LoggingKernel"],
            path: "Sources/Foundations/RouterFoundation"
        ),
        .target(
            name: "AnalyticsFoundation",
            path: "Sources/Foundations/AnalyticsFoundation"
        ),
        .target(
            name: "ErrorReportingFoundation",
            dependencies: ["LoggingKernel"],
            path: "Sources/Foundations/ErrorReportingFoundation"
        ),
        .target(
            name: "FeatureFlagsFoundation",
            dependencies: ["LoggingKernel"],
            path: "Sources/Foundations/FeatureFlagsFoundation"
        ),
        .target(
            name: "PermissionsFoundation",
            path: "Sources/Foundations/PermissionsFoundation"
        ),
        .target(
            name: "SystemPermissionsFoundation",
            dependencies: ["PermissionsFoundation", "LoggingKernel"],
            path: "Sources/Foundations/SystemPermissionsFoundation"
        ),
        .target(
            name: "EntitlementsFoundation",
            path: "Sources/Foundations/EntitlementsFoundation"
        ),
        .target(
            name: "ValidationFoundation",
            path: "Sources/Foundations/ValidationFoundation",
            resources: [.process("Resources")]
        ),
        .target(
            name: "ConnectivityFoundation",
            dependencies: ["ConcurrencyKernel", "LoggingKernel"],
            path: "Sources/Foundations/ConnectivityFoundation"
        ),

        // MARK: Integrations

        .target(
            name: "RouterAnalytics",
            dependencies: ["RouterFoundation", "AnalyticsFoundation"],
            path: "Sources/Integrations/RouterAnalytics"
        ),
        .target(
            name: "RouterAuth",
            dependencies: ["RouterFoundation", "AuthFoundation"],
            path: "Sources/Integrations/RouterAuth"
        ),
        .target(
            name: "RouterPersistence",
            dependencies: ["RouterFoundation", "PersistenceFoundation", "LoggingKernel"],
            path: "Sources/Integrations/RouterPersistence"
        ),
        .target(
            name: "RouterPermissions",
            dependencies: ["RouterFoundation", "PermissionsFoundation"],
            path: "Sources/Integrations/RouterPermissions"
        ),
        .target(
            name: "EntitlementsPermissions",
            dependencies: ["EntitlementsFoundation", "PermissionsFoundation"],
            path: "Sources/Integrations/EntitlementsPermissions"
        ),
        .target(
            name: "DesignComponents",
            dependencies: ["DesignFoundation"],
            path: "Sources/Integrations/DesignComponents"
        ),

        // MARK: Debug

        .target(
            name: "DesignFoundationDebug",
            dependencies: ["DesignFoundation"],
            path: "Sources/Debug/DesignFoundationDebug"
        ),
        .target(
            name: "FeatureFlagsFoundationDebug",
            dependencies: ["FeatureFlagsFoundation"],
            path: "Sources/Debug/FeatureFlagsFoundationDebug"
        ),
        .target(
            name: "RouterFoundationDebug",
            dependencies: ["RouterFoundation"],
            path: "Sources/Debug/RouterFoundationDebug"
        ),

        // MARK: Kernel — tests

        .testTarget(
            name: "DomainKernelTests",
            dependencies: ["DomainKernel"],
            path: "Tests/Kernel/DomainKernelTests"
        ),
        .testTarget(
            name: "ConcurrencyKernelTests",
            dependencies: ["ConcurrencyKernel"],
            path: "Tests/Kernel/ConcurrencyKernelTests"
        ),

        // MARK: Foundations — tests

        .testTarget(
            name: "DesignFoundationTests",
            dependencies: ["DesignFoundation"],
            path: "Tests/Foundations/DesignFoundationTests",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "NetworkFoundationTests",
            dependencies: ["NetworkFoundation"],
            path: "Tests/Foundations/NetworkFoundationTests"
        ),
        .testTarget(
            name: "PersistenceFoundationTests",
            dependencies: ["PersistenceFoundation"],
            path: "Tests/Foundations/PersistenceFoundationTests"
        ),
        .testTarget(
            name: "AuthFoundationTests",
            dependencies: ["AuthFoundation"],
            path: "Tests/Foundations/AuthFoundationTests"
        ),
        .testTarget(
            name: "RouterFoundationTests",
            dependencies: ["RouterFoundation"],
            path: "Tests/Foundations/RouterFoundationTests"
        ),
        .testTarget(
            name: "AnalyticsFoundationTests",
            dependencies: ["AnalyticsFoundation"],
            path: "Tests/Foundations/AnalyticsFoundationTests"
        ),
        .testTarget(
            name: "ErrorReportingFoundationTests",
            dependencies: ["ErrorReportingFoundation", "LoggingKernel"],
            path: "Tests/Foundations/ErrorReportingFoundationTests"
        ),
        .testTarget(
            name: "FeatureFlagsFoundationTests",
            dependencies: ["FeatureFlagsFoundation"],
            path: "Tests/Foundations/FeatureFlagsFoundationTests"
        ),
        .testTarget(
            name: "PermissionsFoundationTests",
            dependencies: ["PermissionsFoundation"],
            path: "Tests/Foundations/PermissionsFoundationTests"
        ),
        .testTarget(
            name: "EntitlementsFoundationTests",
            dependencies: ["EntitlementsFoundation"],
            path: "Tests/Foundations/EntitlementsFoundationTests"
        ),
        .testTarget(
            name: "ValidationFoundationTests",
            dependencies: ["ValidationFoundation"],
            path: "Tests/Foundations/ValidationFoundationTests"
        ),
        .testTarget(
            name: "ConnectivityFoundationTests",
            dependencies: ["ConnectivityFoundation"],
            path: "Tests/Foundations/ConnectivityFoundationTests"
        ),

        // MARK: Integrations — tests

        .testTarget(
            name: "RouterAnalyticsTests",
            dependencies: ["RouterAnalytics"],
            path: "Tests/Integrations/RouterAnalyticsTests"
        ),
        .testTarget(
            name: "RouterAuthTests",
            dependencies: ["RouterAuth"],
            path: "Tests/Integrations/RouterAuthTests"
        ),
        .testTarget(
            name: "RouterPersistenceTests",
            dependencies: ["RouterPersistence"],
            path: "Tests/Integrations/RouterPersistenceTests"
        ),
        .testTarget(
            name: "RouterPermissionsTests",
            dependencies: ["RouterPermissions"],
            path: "Tests/Integrations/RouterPermissionsTests"
        ),
        .testTarget(
            name: "EntitlementsPermissionsTests",
            dependencies: ["EntitlementsPermissions"],
            path: "Tests/Integrations/EntitlementsPermissionsTests"
        ),
        .testTarget(
            name: "DesignComponentsTests",
            dependencies: ["DesignComponents"],
            path: "Tests/Integrations/DesignComponentsTests"
        )
    ],
    swiftLanguageModes: [.v6]
)
