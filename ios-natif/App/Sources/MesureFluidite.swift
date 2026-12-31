#if DEBUG
import UIKit

/// Pour les essais (`-mesurer oui`) : ce que l'écran a perdu. Une étiquette invisible, au-dessus de tout, garde les trous de plus de 25 ms
/// entre deux images : « FLUIDITE 12034 5021:83 5210:41 » (maintenant, puis le moment et la longueur de chaque trou, en millisecondes).
@MainActor
final class MesureFluidite: NSObject {
    static let partagee = MesureFluidite()
    private var fenetre: UIWindow?
    private let etiquette = UILabel()
    private var horloge: CADisplayLink?
    private var debut = 0.0, dernier = 0.0, ecrit = 0.0
    private var trous: [String] = []
    /// Vingt lignes de la bibliothèque, en millisecondes : le fichier cherché comme avant (`Bundle` : les vingt premiers, les mêmes, vingt
    /// absents, puis vingt vidéos), comme maintenant, et leurs petites images.
    private var banc = ""

    func commencer() {
        guard fenetre == nil, ProcessInfo.processInfo.arguments.contains("-mesurer"),
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let f = UIWindow(windowScene: scene)
        f.frame = CGRect(x: 0, y: 0, width: 4, height: 4)
        f.windowLevel = .alert + 1
        f.isUserInteractionEnabled = false
        etiquette.frame = f.bounds
        etiquette.alpha = 0.02
        etiquette.isAccessibilityElement = true
        f.addSubview(etiquette)
        f.isHidden = false
        fenetre = f
        debut = CACurrentMediaTime()
        #if arch(arm64)
        Releve.partage.commencer()
        #endif
        banc = mesurerVingtLignes()
        let h = CADisplayLink(target: self, selector: #selector(passer))
        h.add(to: .main, forMode: .common)
        horloge = h
    }

    private func mesurerVingtLignes() -> String {
        func temps(_ fait: () -> Void) -> String {
            let depart = CACurrentMediaTime()
            fait()
            return String(format: "%.1f", (CACurrentMediaTime() - depart) * 1000)
        }
        let dossier = Bundle.main.url(forResource: "GestesEncre", withExtension: nil)
        let noms = (dossier.flatMap { try? FileManager.default.contentsOfDirectory(atPath: $0.path) } ?? []).filter { $0.hasSuffix(".geste") }.sorted().prefix(20).map { String($0.dropLast(6)) }
        func chercher(_ suffixe: String, _ ext: String, _ ou: String) -> String { temps { for n in noms { _ = Bundle.main.url(forResource: n + suffixe, withExtension: ext, subdirectory: ou) } } }
        return [chercher("", "geste", "GestesEncre"), chercher("", "geste", "GestesEncre"), chercher("-absent", "geste", "GestesEncre"), chercher("", "jpg", "VideosSW"),
                temps { for n in noms { _ = GestesEncre.geste(n, nom: nil) } },
                temps { for n in noms { if let u = GestesEncre.geste(n, nom: nil) { _ = GestesEncre.apercu(u) } } }].joined(separator: " ")
    }

    @objc private func passer(_ h: CADisplayLink) {
        let maintenant = CACurrentMediaTime()
        if dernier > 0, maintenant - dernier > 0.025 { trous.append("\(Int((maintenant - debut) * 1000)):\(Int((maintenant - dernier) * 1000))") }
        dernier = maintenant
        guard maintenant - ecrit > 0.4 else { return }
        ecrit = maintenant
        etiquette.accessibilityValue = banc
        etiquette.accessibilityLabel = "FLUIDITE \(Int((maintenant - debut) * 1000)) " + trous.suffix(150).joined(separator: " ")
    }
}
#endif
