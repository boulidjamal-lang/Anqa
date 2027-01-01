import Foundation
import SwiftUI

// Compilé dans l'app ET dans l'extension : la journée telle que le widget de l'écran d'accueil la montre. L'app l'écrit
// dans le groupe partagé à chaque changement de la journée ; le widget la lit.

/// Les chiffres du jour pour le widget.
struct ResumeWidget: Codable, Equatable {
    /// « 2026-12-17 » : un résumé d'un autre jour n'est plus montré.
    var jour: String
    var objectif: Double
    var mange: Double
    var proteines: Double
    var proteinesObjectif: Double
    /// En millilitres, comme dans l'app.
    var eauBue: Double
    var eauBesoin: Double
    var pas: Double
    /// Ce qu'on peut manger de plus que l'objectif sans l'avoir dépassé (`Cibles.marge`) ; absent des résumés d'avant.
    var marge: Double? = nil

    var reste: Double { objectif - mange }
    var depasse: Bool { mange > objectif * (1 + (marge ?? 0.05)) }
    /// Au-dessus de l'objectif, mais à peine : il est atteint.
    var atteint: Bool { reste.rounded() < 0 && !depasse }
    var part: Double { objectif > 0 ? min(1, max(0, mange / objectif)) : 0 }
    var partEau: Double { eauBesoin > 0 ? min(1, eauBue / eauBesoin) : 0 }

    static let groupe = "group.com.jambou.askesis"
    /// La seconde app TestFlight (com.jambou.askesis.natif, `scripts/seconde-app.sh`) a le même groupe : ses clés sont à part,
    /// pour que chaque widget montre le compte de son app.
    static let suffixe = (Bundle.main.bundleIdentifier ?? "").hasPrefix("com.jambou.askesis.natif") ? "2" : ""
    static let cle = "resume-jour" + suffixe

    static func lire() -> ResumeWidget? {
        guard let d = UserDefaults(suiteName: groupe)?.data(forKey: cle) else { return nil }
        return try? JSONDecoder().decode(ResumeWidget.self, from: d)
    }

    /// Écrit le résumé ; `true` s'il a changé (le widget est alors redessiné).
    @discardableResult
    func ecrire() -> Bool {
        guard ResumeWidget.lire() != self, let d = try? JSONEncoder().encode(self) else { return false }
        UserDefaults(suiteName: ResumeWidget.groupe)?.set(d, forKey: ResumeWidget.cle)
        return true
    }

    /// « 2026-12-17 » pour une date, dans le fuseau de l'iPhone.
    static func jour(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    /// « 1 149 ».
    static func nombre(_ v: Double) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        return f.string(from: NSNumber(value: v.rounded())) ?? "\(Int(v.rounded()))"
    }

    /// Des millilitres écrits en litres : « 0,25 », « 1,5 », « 3 ».
    static func litres(_ ml: Double) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = 2
        return f.string(from: NSNumber(value: ml / 1000)) ?? String(format: "%.2f", ml / 1000)
    }
}

/// Les couleurs de l'app pour le widget, claires ou sombres selon l'iPhone.
enum CouleursWidget {
    private static func c(_ clair: UInt32, _ sombre: UInt32) -> Color {
        func ui(_ h: UInt32) -> UIColor { UIColor(red: CGFloat((h >> 16) & 0xFF) / 255, green: CGFloat((h >> 8) & 0xFF) / 255, blue: CGFloat(h & 0xFF) / 255, alpha: 1) }
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? ui(sombre) : ui(clair) })
    }
    static let fond = c(0xF2EADB, 0x1A1613)
    static let encre = c(0x211A1D, 0xF7EFE3)
    static let gris = c(0x6A6052, 0xA99F91)
    static let creux = c(0xE0D5C0, 0x352E28)
    static let corail = c(0xF2603C, 0xFF7A59)
    static let olive = c(0x7F9437, 0xA6BA55)
    static let eau = c(0x2F7E98, 0x4FA6C0)
    static let alerte = c(0xB42318, 0xFF8A80)
}
