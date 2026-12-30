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
        let h = CADisplayLink(target: self, selector: #selector(passer))
        h.add(to: .main, forMode: .common)
        horloge = h
    }

    @objc private func passer(_ h: CADisplayLink) {
        let maintenant = CACurrentMediaTime()
        if dernier > 0, maintenant - dernier > 0.025 { trous.append("\(Int((maintenant - debut) * 1000)):\(Int((maintenant - dernier) * 1000))") }
        dernier = maintenant
        guard maintenant - ecrit > 0.4 else { return }
        ecrit = maintenant
        etiquette.accessibilityLabel = "FLUIDITE \(Int((maintenant - debut) * 1000)) " + trous.suffix(150).joined(separator: " ")
    }
}
#endif
