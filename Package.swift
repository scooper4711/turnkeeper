// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Turnkeeper",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "TurnkeeperKit", targets: ["TurnkeeperKit"]),
        .library(name: "TurnkeeperUI", targets: ["TurnkeeperUI"]),
        .executable(name: "Turnkeeper", targets: ["Turnkeeper"]),
        .executable(name: "BestiaryImport", targets: ["BestiaryImport"])
    ],
    dependencies: [
        .package(url: "https://github.com/scooper4711/tabletop-kit.git", from: "1.67.0")
    ],
    targets: [
        // The rules of a fight and of a subsystem: values only, nothing about the library.
        .target(name: "FightRules", dependencies: [.product(name: "Bestiary", package: "tabletop-kit")]),
        .target(name: "TurnkeeperKit", dependencies: [
            "FightRules",
            .product(name: "Bestiary", package: "tabletop-kit"),
            .product(name: "CreatureArt", package: "tabletop-kit"),
            .product(name: "OrganizedPlay", package: "tabletop-kit"),
            .product(name: "PictureText", package: "tabletop-kit"),
            .product(name: "SharedLibraries", package: "tabletop-kit"),
            .product(name: "TablesideShared", package: "tabletop-kit"),
            .product(name: "TablesideSync", package: "tabletop-kit")
        ]),
        .target(name: "TurnkeeperUI", dependencies: [
            "FightRules", "TurnkeeperKit", "CharacterImport", "PaizoReporting", "DemoContent",
            .product(name: "ArtExtraction", package: "tabletop-kit"),
            .product(name: "BattleCards", package: "tabletop-kit"),
            .product(name: "ArtPieces", package: "tabletop-kit"),
            .product(name: "PaintedSkins", package: "tabletop-kit"),
            .product(name: "CreatureArt", package: "tabletop-kit"),
            .product(name: "AppNotices", package: "tabletop-kit"),
            .product(name: "DocumentCapture", package: "tabletop-kit"),
            .product(name: "OrganizedPlay", package: "tabletop-kit"),
            .product(name: "SharedLibraries", package: "tabletop-kit"),
            .product(name: "TablesideAccounts", package: "tabletop-kit"),
            .product(name: "TablesideShared", package: "tabletop-kit"),
            .product(name: "TablesideSync", package: "tabletop-kit")
            // The apps bundle Resources/Rules themselves: scripts/build-app.sh and the Xcode project.
        ], exclude: ["Resources"]),
        .target(name: "CharacterImport", dependencies: ["TurnkeeperKit"]),
        // What the demo shows and is told to show, and its stand-in for the internet: nothing of the app's own.
        .target(name: "DemoContent", dependencies: [
            "FightRules", "TurnkeeperKit", "CharacterImport",
            .product(name: "Bestiary", package: "tabletop-kit"),
            .product(name: "OrganizedPlay", package: "tabletop-kit")
        ]),
        .target(name: "PaizoReporting", dependencies: [
            "TurnkeeperKit", .product(name: "OrganizedPlay", package: "tabletop-kit"),
            .product(name: "TablesideAccounts", package: "tabletop-kit"),
            .product(name: "TablesideShared", package: "tabletop-kit")
        ]),
        .executableTarget(name: "Turnkeeper", dependencies: ["TurnkeeperUI"]),
        .executableTarget(name: "BestiaryImport", dependencies: [
            .product(name: "CreatureImport", package: "tabletop-kit"),
            .product(name: "SourceAttribution", package: "tabletop-kit")
        ]),
        .executableTarget(name: "CardSnapshots", dependencies: ["TurnkeeperUI"]),
        .testTarget(
            name: "TurnkeeperKitTests",
            dependencies: ["FightRules", "TurnkeeperKit", .product(name: "TablesideShared", package: "tabletop-kit"),
                           .product(name: "OrganizedPlay", package: "tabletop-kit"),
                           .product(name: "PictureTextTestSupport", package: "tabletop-kit"),
                           .product(name: "SharedLibraries", package: "tabletop-kit"),
                           .product(name: "TablesideSync", package: "tabletop-kit"),
                           // For the painted pages' colors: checked against the kit's faces (PaintedPaletteTests).
                           .product(name: "ArtPieces", package: "tabletop-kit"),
                           .product(name: "PaintedSkins", package: "tabletop-kit")],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(
            name: "PaizoReportingTests",
            dependencies: ["PaizoReporting", "TurnkeeperKit", .product(name: "OrganizedPlay", package: "tabletop-kit"),
                           .product(name: "TablesideAccounts", package: "tabletop-kit"),
                           .product(name: "TablesideAccountsTestSupport", package: "tabletop-kit"),
                           .product(name: "TablesideShared", package: "tabletop-kit")],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(name: "DemoContentTests", dependencies: [
            "DemoContent", "FightRules", "TurnkeeperKit", "CharacterImport",
            .product(name: "Bestiary", package: "tabletop-kit"),
            .product(name: "OrganizedPlay", package: "tabletop-kit")
        ]),
        .testTarget(
            name: "CharacterImportTests",
            dependencies: ["CharacterImport"],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(name: "BestiaryImportTests", dependencies: [
            "BestiaryImport", .product(name: "CreatureImport", package: "tabletop-kit"),
            .product(name: "SourceAttribution", package: "tabletop-kit")
        ]),
        // Views hosted in a window, for what only shows once SwiftUI runs them.
        .testTarget(name: "TurnkeeperViewTests", dependencies: [
            "TurnkeeperUI", "DemoContent", "PaizoReporting",
            .product(name: "TablesideAccounts", package: "tabletop-kit"),
            .product(name: "TablesideShared", package: "tabletop-kit")
        ])
    ]
)
