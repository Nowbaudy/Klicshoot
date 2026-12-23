// swift-tools-version: 6.2
import PackageDescription

let reglages: [SwiftSetting] = [.treatAllWarnings(as: .error)]
// SwiftPM passe à l'éditeur de liens deux dossiers absents des Command Line Tools d'Apple.
// Seuls ces avertissements-là sont masqués ; ceux de Swift restent des erreurs.
let liens: [LinkerSetting] = [.unsafeFlags(["-Xlinker", "-w"])]

let package = Package(
    name: "Klicshoot",
    platforms: [.macOS("27.0")],
    targets: [
        // Logique pure : géométrie, historique, rendu, export.
        .target(name: "KlicshootCore", swiftSettings: reglages, linkerSettings: liens),
        // Application : capture, overlay, réglages.
        .executableTarget(name: "Klicshoot", dependencies: ["KlicshootCore"], swiftSettings: reglages, linkerSettings: liens),
        .testTarget(name: "KlicshootTests", dependencies: ["Klicshoot", "KlicshootCore"], swiftSettings: reglages, linkerSettings: liens),
    ],
    swiftLanguageModes: [.v6]
)
