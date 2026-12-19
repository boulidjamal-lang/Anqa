// swift-tools-version: 5.9
// Le cœur d'Askēsis pour l'app iPhone : modèle de données, fusion et synchronisation, calculs.
// Rien d'autre que Foundation : il se compile et se teste aussi hors d'un Mac. Les mêmes règles que l'appli web,
// vérifiées par des vecteurs tirés d'elle (Tests/AskesisCoeurTests/Vecteurs).
import PackageDescription

let package = Package(
    name: "AskesisCoeur",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "AskesisCoeur", targets: ["AskesisCoeur"])
    ],
    targets: [
        .target(name: "AskesisCoeur", resources: [.copy("Ressources/recettes-askesis.json"), .copy("Ressources/mannequin.json"), .copy("Ressources/ciqual.json")]),
        .testTarget(
            name: "AskesisCoeurTests",
            dependencies: ["AskesisCoeur"],
            resources: [.copy("Vecteurs")]
        )
    ]
)
