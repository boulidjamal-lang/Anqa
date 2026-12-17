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
    var eauBue: Double
    var eauBesoin: Double
    var pas: Double

    var reste: Double { objectif - mange }
    var part: Double { objectif > 0 ? min(1, max(0, mange / objectif)) : 0 }
    var partEau: Double { eauBesoin > 0 ? min(1, eauBue / eauBesoin) : 0 }

    static let groupe = "group.com.jambou.askesis"
    static let cle = "resume-jour"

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

    /// « 0,6 ».
    static func litres(_ v: Double) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = 1
        return f.string(from: NSNumber(value: v)) ?? String(format: "%.1f", v)
    }
}

/// Les couleurs d'Olive pour le widget, claires ou sombres selon l'iPhone.
enum CouleursWidget {
    private static func c(_ clair: UInt32, _ sombre: UInt32) -> Color {
        func ui(_ h: UInt32) -> UIColor { UIColor(red: CGFloat((h >> 16) & 0xFF) / 255, green: CGFloat((h >> 8) & 0xFF) / 255, blue: CGFloat(h & 0xFF) / 255, alpha: 1) }
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? ui(sombre) : ui(clair) })
    }
    static let fond = c(0xFFF6EE, 0x17131F)
    static let encre = c(0x2B2340, 0xF4EFFA)
    static let gris = c(0x7A7190, 0xA9A1BC)
    static let creux = c(0xF4E8DC, 0x2A2433)
    static let corail = c(0xF2603C, 0xFF7A59)
    static let ciel = c(0x3AA0F0, 0x6CC0FF)
    static let menthe = c(0x3DBE7A, 0x5FD99A)
}
