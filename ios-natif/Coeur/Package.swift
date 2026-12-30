// swift-tools-version: 5.9
// Le cœur d'Askēsis pour l'app iPhone : modèle de données, fusion et synchronisation, calculs.
// Rien d'autre que Foundation (et, pour lire les gestes animés, le décodeur dav1d en C, livré avec) : il se compile et se teste aussi hors d'un Mac. Les mêmes règles que l'appli web,
// vérifiées par des vecteurs tirés d'elle (Tests/AskesisCoeurTests/Vecteurs).
import PackageDescription

let package = Package(
    name: "AskesisCoeur",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "AskesisCoeur", targets: ["AskesisCoeur"])
    ],
    targets: [
        // Les gestes à l'encre : le décodeur AV1 dav1d (BSD) et le petit lecteur de nos fichiers `.geste`. Toujours optimisé, même en
        // mise au point : sinon une image prend dix fois plus de temps. Les gabarits (`_tmpl.c`) et l'assembleur des puces ARM (`arm/`) sont
        // compilés par `seize/`.
        .target(
            name: "Gestes",
            exclude: ["dav1d/COPYING", "dav1d/LISEZMOI.txt", "dav1d/src/arm/64", "dav1d/src/arm/asm.S", "dav1d/src/arm/cpu.c"] + ["cdef_apply", "cdef", "fg_apply", "filmgrain", "ipred_prepare", "ipred", "itx", "lf_apply", "loopfilter", "looprestoration", "lr_apply", "mc", "recon"].map { "dav1d/src/\($0)_tmpl.c" },
            cSettings: [
                .headerSearchPath("."), .headerSearchPath("dav1d"),
                .define("_GNU_SOURCE", .when(platforms: [.linux])),
                .unsafeFlags(["-O3", "-w"])
            ]
        ),
        .target(name: "AskesisCoeur", dependencies: ["Gestes"], resources: [.copy("Ressources/recettes-askesis.json"), .copy("Ressources/mannequin.json"), .copy("Ressources/ciqual.json")]),
        .testTarget(
            name: "AskesisCoeurTests",
            dependencies: ["AskesisCoeur"],
            resources: [.copy("Vecteurs")]
        )
    ]
)
