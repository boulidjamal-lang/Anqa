// swift-tools-version: 6.2
import PackageDescription

// IA locale de l'app : Gemma 4 E2B (Google) ou Qwen3-VL 4B (Alibaba), licence
// Apache 2.0, sur la puce de l'iPhone, par MLX. Le modèle n'est pas dans l'app :
// il est téléchargé une fois (3,1 à 3,6 Go) depuis Hugging Face, sans compte, à
// une révision figée.
// MLXGuidedGeneration impose la forme des réponses (schéma JSON).
let package = Package(
    name: "IALocale",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "IALocale", targets: ["IALocale"])
    ],
    dependencies: [
        .package(url: "https://github.com/ml-explore/mlx-swift-lm", .upToNextMinor(from: "3.33.0")),
        .package(url: "https://github.com/huggingface/swift-transformers", .upToNextMinor(from: "1.4.0")),
    ],
    targets: [
        .target(
            name: "IALocale",
            dependencies: [
                .product(name: "MLXVLM", package: "mlx-swift-lm"),
                .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
                .product(name: "MLXGuidedGeneration", package: "mlx-swift-lm"),
                .product(name: "Tokenizers", package: "swift-transformers"),
            ],
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
