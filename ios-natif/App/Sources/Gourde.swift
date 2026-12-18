import SwiftUI
import UIKit
import CoreMotion

/// La gourde de l'hydratation : une bouteille de sport en verre, dessinée image par image comme dans l'appli web. Le verre a de
/// l'épaisseur (bords qui accrochent la lumière, reflets, fond épais), l'eau monte avec ce qui a été bu, sa surface est une vraie
/// simulation (une rangée de ressorts qui se tirent : une éclaboussure fait des ondes qui rebondissent sur les parois), elle penche avec
/// le téléphone et clapote quand on le secoue. Quand on ajoute de l'eau, le bouchon se dévisse, un filet tombe en accélérant et frappe
/// la surface (ondes, gouttes, bulles), le niveau monte, puis le bouchon revient.
/// Repère : le coin haut gauche de la gourde (60 × 86), la toile déborde au-dessus (le filet) et autour (l'ombre).
final class MoteurGourde {
    static let plein = 37.4, vide = 80.8, x0 = 30.0, source = -22.0, gravite = 0.0016
    static let n = 36, xg = 11.6, xd = 48.4
    static let marges = (haut: 24.0, cote: 8.0, bas: 8.0)
    static let largeur = 60 + 2 * marges.cote, hauteur = 86 + marges.haut + marges.bas

    struct Goutte { var x, y, vx, vy, r: Double }
    struct Bulle { var x, y, r, vy, phase: Double }

    /// Un versement (ou un retrait) en cours (`gourdeAnim`).
    struct Versement {
        var ajout: Bool
        var t0: Double
        var quota: Double
        var atteintAvant: Bool
        var depuis, vers, part: Double
        var mlDepuis, mlVers, mlAffiche, cumul: Double
        var impact: Double?
        var debutMontee: Double?
        var finVersement: Double?
        var tete = MoteurGourde.source
        var queue: Double?
        var debutQueue = 0.0
        var finQueue: Double?
        var chocSuivant = 0.0, goutteSuivante = 0.0, bulleSuivante = 0.0
        var recompense = false
    }

    var part = 0.04, cible = 0.04, vPart = 0.0
    var h = [Double](repeating: 0, count: n + 1), v = [Double](repeating: 0, count: n + 1)
    private var gauche = [Double](repeating: 0, count: n + 1), droite = [Double](repeating: 0, count: n + 1)
    var incl = 0.0, vIncl = 0.0, inclTel = 0.0, vTel = 0.0, inclCible = 0.0
    var gouttes: [Goutte] = [], bulles: [Bulle] = []
    var bouchon = 0.0, eclat = 0.0, ok = 0.0, vOk = 0.0
    var t = 0.0
    var atteint = false
    var anim: Versement?
    /// Le total qui défile pendant le versement, en litres (« 0,75 »), ou `nil` hors versement.
    var texteAffiche: String?
    private var dernier = 0.0, reste = 0.0

    // MARK: Géométrie

    private static func forme(_ e: Double) -> Path {
        var p = Path()
        let g = 10 + e, d = 50 - e, cg = 10.9 + e, cd = 49.1 - e, b = 84 - 2 * e, r = 7.5 - e * 1.3
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        p.move(to: pt(22.5 + e, 19.5)); p.addLine(to: pt(22.5 + e, 22.5 + e * 0.25))
        p.addCurve(to: pt(g, 35 + e * 0.4), control1: pt(22.5 + e, 27.5 + e * 0.6), control2: pt(g, 27 + e * 0.8))
        p.addLine(to: pt(g, 50)); p.addCurve(to: pt(cg, 60), control1: pt(g, 55), control2: pt(cg, 56)); p.addCurve(to: pt(g, 70), control1: pt(cg, 64), control2: pt(g, 65))
        p.addLine(to: pt(g, b - r)); p.addArc(tangent1End: pt(g, b), tangent2End: pt(g + r, b), radius: r)
        p.addLine(to: pt(d - r, b)); p.addArc(tangent1End: pt(d, b), tangent2End: pt(d, b - r), radius: r)
        p.addLine(to: pt(d, 70)); p.addCurve(to: pt(cd, 60), control1: pt(d, 65), control2: pt(cd, 64)); p.addCurve(to: pt(d, 50), control1: pt(cd, 56), control2: pt(d, 55))
        p.addLine(to: pt(d, 35 + e * 0.4)); p.addCurve(to: pt(37.5 - e, 22.5 + e * 0.25), control1: pt(d, 27 + e * 0.8), control2: pt(37.5 - e, 27.5 + e * 0.6)); p.addLine(to: pt(37.5 - e, 19.5))
        return p
    }
    static let exterieur: Path = { var p = MoteurGourde.forme(0); p.closeSubpath(); return p }()
    static let interieur: Path = { var p = MoteurGourde.forme(1.6); p.closeSubpath(); return p }()
    static let bordInterieur: Path = MoteurGourde.forme(1.6)

    static func ySurface(_ part: Double) -> Double { vide - part * (vide - plein) }
    static func partGourde(_ ml: Double, _ quota: Double) -> Double { max(0.04, min(1, (quota > 0 ? max(0, min(100, ml / quota * 100)) : 0) / 100)) }
    static func litres(_ ml: Double) -> String {
        let v = (ml / 10).rounded() / 100
        return JSONFormat.fr(v)
    }
    private static func adoucir(_ x: Double) -> Double {
        let x = max(0, min(1, x))
        return x < 0.5 ? 2 * x * x : 1 - pow(2 - 2 * x, 2) / 2
    }
    private static func duree(_ ml: Double) -> Double { min(1400, 380 + 0.75 * abs(ml)) }

    // MARK: Simulation

    /// Bouteille penchée avec peu d'eau : la surface passerait sous le fond d'un côté ; l'eau se rassemble dans le coin bas.
    private func pivot(_ ySurf: Double, _ pente: Double) -> Double {
        let l = Self.xd - Self.xg, prof = Self.vide - ySurf, p = abs(pente)
        if p < 1e-4 || p * l / 2 <= prof { return ySurf }
        let base = min(l, (2 * max(0, prof) * l / p).squareRoot())
        return Self.vide - p * (base - l / 2)
    }

    /// La ligne de la surface : le niveau, l'inclinaison, les ondes simulées, la houle lente et le ménisque contre le verre.
    func surface(_ ySurf: Double) -> [CGPoint] {
        let sec = t / 1000, pente = incl + inclTel, yMilieu = pivot(ySurf, pente)
        return (0...Self.n).map { i in
            let x = Self.xg + (Self.xd - Self.xg) * Double(i) / Double(Self.n)
            let houle = 0.42 * sin(x * 0.21 + sec * 1.6) + 0.26 * sin(x * 0.47 - sec * 2.3 + 1.3) + 0.12 * sin(x * 0.93 + sec * 3.1)
            let menisque = -0.75 * (exp(-(x - Self.xg) / 1.3) + exp(-(Self.xd - x) / 1.3))
            return CGPoint(x: x, y: yMilieu + pente * (x - Self.x0) + h[i] + houle + menisque)
        }
    }

    private func surfaceEnX(_ pts: [CGPoint], _ x: Double) -> Double {
        let i = max(0, min(Self.n, Int(((x - Self.xg) / (Self.xd - Self.xg) * Double(Self.n)).rounded())))
        return Double(pts[i].y)
    }

    func impulsion(_ x: Double, _ force: Double) {
        let i = Int(((x - Self.xg) / (Self.xd - Self.xg) * Double(Self.n)).rounded())
        for j in -1...1 { let k = i + j; if k >= 0 && k <= Self.n { v[k] += force * (j != 0 ? 0.5 : 1) } }
    }

    private func lancerGouttes(_ ySurf: Double, _ n: Int) {
        for _ in 0..<n {
            gouttes.append(Goutte(x: Self.x0 + (Double.random(in: 0..<1) - 0.5) * 2.5, y: ySurf - 0.8, vx: (Double.random(in: 0..<1) - 0.5) * 0.7,
                                  vy: -(0.9 + Double.random(in: 0..<1) * 0.8), r: 0.55 + Double.random(in: 0..<1) * 0.55))
        }
    }

    /// Un pas de 1/60 s : les ressorts de la surface, l'inclinaison, le niveau hors versement, les gouttes et les bulles.
    private func pas() {
        let n = Self.n
        for i in 0...n { v[i] += -0.025 * h[i] - 0.03 * v[i]; h[i] = max(-7, min(7, h[i] + v[i])) }
        for _ in 0..<6 {
            for i in 0...n {
                if i > 0 { gauche[i] = 0.24 * (h[i] - h[i - 1]); v[i - 1] += gauche[i] }
                if i < n { droite[i] = 0.24 * (h[i] - h[i + 1]); v[i + 1] += droite[i] }
            }
            for i in 0...n { if i > 0 { h[i - 1] += gauche[i] }; if i < n { h[i + 1] += droite[i] } }
        }
        vIncl += -0.006 * incl - 0.035 * vIncl; incl += vIncl
        // Le téléphone penché : la surface rejoint l'horizontale avec l'inertie de l'eau.
        vTel += -0.03 * (inclTel - inclCible) - 0.11 * vTel; inclTel += vTel
        if anim == nil { vPart += (cible - part) * 0.02 - vPart * 0.2; part += vPart }
        let cibleOk = atteint ? 1.0 : 0.0
        vOk += (cibleOk - ok) * 0.09 - vOk * 0.28; ok += vOk
        if abs(cibleOk - ok) < 0.003 && abs(vOk) < 0.003 { ok = cibleOk; vOk = 0 }
        let pts = surface(Self.ySurface(part))
        gouttes = gouttes.compactMap { d in
            var d = d
            d.vy += 0.055; d.x += d.vx; d.y += d.vy
            if d.vy > 0 && d.y > surfaceEnX(pts, d.x) { impulsion(d.x, 0.35 * d.r); return nil }
            return d.y < 95 ? d : nil
        }
        bulles = bulles.compactMap { b in
            var b = b
            b.vy = max(-0.42, b.vy - 0.012); b.y += b.vy; b.x += 0.12 * sin(t / 180 + b.phase)
            return b.y > surfaceEnX(pts, b.x) + b.r + 0.3 ? b : nil
        }
    }

    /// Ce qui bouge encore : de quoi décider si la gourde doit continuer à s'animer.
    var energie: Double {
        var e = 0.0
        for i in 0...Self.n { e += abs(h[i]) + abs(v[i]) }
        return e + abs(incl) * 60 + abs(vIncl) * 600 + abs(inclTel - inclCible) * 60 + abs(vTel) * 600 + abs(cible - part) * 80 + abs(vPart) * 400
            + Double(gouttes.count + bulles.count) + abs((atteint ? 1 : 0) - ok) * 10 + abs(vOk) * 50 + (bouchon > 0 ? 1 : 0)
    }

    /// Avance la simulation jusqu'à `now` (millisecondes).
    func avancer(_ now: Double) {
        let dt = dernier > 0 ? min(100, now - dernier) : 16.7
        dernier = now
        t = now
        if anim != nil { etapeVersement(now) }
        reste += dt
        var n = 0
        while reste >= 16.67 && n < 6 { reste -= 16.67; n += 1; pas() }
        if n == 6 { reste = 0 }
    }

    // MARK: Le niveau, le versement

    func niveau(_ nouvelle: Double, immediat: Bool) {
        if immediat || dernier == 0 { part = nouvelle; vPart = 0 }
        cible = nouvelle
    }

    /// Verse ou retire de l'eau : `avantMl` → `apresMl` (`verserGourde`).
    func verser(avantMl: Double, apresMl: Double, quota: Double, now: Double) {
        guard avantMl != apresMl else { return }
        let ajout = apresMl > avantMl
        if var a = anim, a.ajout, ajout, a.queue == nil {
            // Appui pendant que l'eau coule : même filet, jusqu'au nouveau total.
            a.cumul += apresMl - avantMl
            a.vers = Self.partGourde(apresMl, quota); a.mlVers = apresMl
            if a.impact != nil {
                a.depuis = a.part; a.mlDepuis = a.mlAffiche; a.debutMontee = now
                a.finVersement = max(a.finVersement ?? now, now) + Self.duree(apresMl - avantMl) * 0.8
            }
            anim = a
            return
        }
        let depuis = anim?.part ?? part, mlDepuis = anim?.mlAffiche ?? avantMl
        if anim != nil { arreter() }
        anim = Versement(ajout: ajout, t0: now, quota: quota, atteintAvant: avantMl >= quota, depuis: depuis, vers: Self.partGourde(apresMl, quota), part: depuis,
                         mlDepuis: mlDepuis, mlVers: apresMl, mlAffiche: mlDepuis, cumul: apresMl - avantMl, impact: ajout ? nil : now, debutMontee: ajout ? nil : now,
                         finVersement: ajout ? nil : now + 560)
    }

    func arreter() {
        guard let a = anim else { return }
        anim = nil
        part = a.part; vPart = 0; bouchon = 0
        texteAffiche = nil
    }

    private func etapeVersement(_ now: Double) {
        guard var a = anim else { return }
        var ySurf = Self.ySurface(a.part)
        if a.ajout {
            if a.finQueue == nil { bouchon = min(1, bouchon + 0.09) }
            if a.impact == nil {
                let tt = max(0, now - a.t0 - 140)
                a.tete = Self.source + 0.5 * Self.gravite * tt * tt
                if a.tete >= ySurf {
                    a.impact = now; a.debutMontee = now
                    a.finVersement = now + Self.duree(a.cumul)
                    impulsion(Self.x0, 2.4)
                    lancerGouttes(ySurf, 5)
                }
            }
            if let fin = a.finVersement, now >= fin, a.queue == nil { a.queue = Self.source; a.debutQueue = now }
            if a.queue != nil, a.finQueue == nil {
                let tt = now - a.debutQueue
                let nouvelle = Self.source + 0.5 * Self.gravite * tt * tt
                a.queue = nouvelle
                if nouvelle >= ySurf { a.finQueue = now; recompense(&a) }
            }
        } else if now - a.t0 < 80 {
            vIncl += 0.004
        }
        if a.finQueue != nil || !a.ajout { bouchon = max(0, bouchon - 0.07) }
        if let debut = a.debutMontee, let fin = a.finVersement {
            let k = Self.adoucir((now - debut) / max(1, fin - debut))
            a.part = a.depuis + (a.vers - a.depuis) * k
            a.mlAffiche = a.mlDepuis + (a.mlVers - a.mlDepuis) * k
        }
        if !a.ajout, let fin = a.finVersement, now >= fin { recompense(&a) }
        part = a.part; vPart = 0; cible = a.vers
        ySurf = Self.ySurface(a.part)
        texteAffiche = Self.litres(a.mlAffiche)
        // Sous le filet : la surface frappée, des gouttes, des bulles qui plongent puis remontent.
        if a.ajout, a.impact != nil, a.finQueue == nil {
            if now >= a.chocSuivant { impulsion(Self.x0 + (Double.random(in: 0..<1) - 0.5) * 2, 0.7); a.chocSuivant = now + 90 }
            if now >= a.goutteSuivante { lancerGouttes(ySurf, 1); a.goutteSuivante = now + 110 }
            if now >= a.bulleSuivante {
                bulles.append(Bulle(x: Self.x0 + (Double.random(in: 0..<1) - 0.5) * 5, y: ySurf + 2, r: 0.5 + Double.random(in: 0..<1) * 0.8, vy: 0.5 + Double.random(in: 0..<1) * 0.5, phase: Double.random(in: 0..<6)))
                a.bulleSuivante = now + 70
            }
        }
        // Fin : l'eau ne coule plus et le bouchon est revenu.
        let fini = (!a.ajout || a.finQueue != nil) && bouchon == 0 && now - (a.finQueue ?? a.finVersement ?? now) > 900
        anim = a
        if fini { arreter() }
    }

    /// Dès que l'eau a fini de couler : un éclat traverse la gourde si l'objectif vient d'être atteint.
    private func recompense(_ a: inout Versement) {
        if a.recompense { return }
        a.recompense = true
        let atteintMaintenant = a.mlVers >= a.quota
        atteint = atteintMaintenant
        if atteintMaintenant && !a.atteintAvant { eclat = t }
    }

    // MARK: Les capteurs

    /// Le haut du monde, vu dans le repère de l'appareil (x à droite, y vers son haut, z hors de l'écran).
    func pencher(haut: (x: Double, y: Double, z: Double)) {
        // À plat (le haut sort de l'écran) ou à l'envers : l'effet s'efface.
        let poids = max(0, min(1, (haut.y - 0.12) / 0.3))
        inclCible = poids == 0 ? 0 : poids * max(-1.1, min(1.1, haut.x / max(haut.y, 0.12)))
    }

    /// Une secousse : l'eau, en retard sur la bouteille, monte du côté opposé au mouvement.
    func secouer(ax: Double, ay: Double) {
        if abs(ax) > 0.8 { vIncl += max(-0.012, min(0.012, ax * 0.0012)) }
        if abs(ay) > 1.2 { impulsion(Self.xg + Double.random(in: 0..<1) * (Self.xd - Self.xg), max(-1, min(1, ay * 0.12))) }
    }
}

/// Les nombres écrits à la française (« 0,25 », « 2 »).
enum JSONFormat {
    private static let formateur: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.maximumFractionDigits = 2
        f.minimumFractionDigits = 0
        return f
    }()

    static func fr(_ v: Double) -> String { formateur.string(from: NSNumber(value: v)) ?? String(v) }
}

/// Les capteurs de mouvement, écoutés seulement pendant que la gourde est à l'écran.
final class CapteursGourde {
    private let gestionnaire = CMMotionManager()
    private weak var moteur: MoteurGourde?

    func demarrer(_ moteur: MoteurGourde) {
        self.moteur = moteur
        guard gestionnaire.isDeviceMotionAvailable, !gestionnaire.isDeviceMotionActive else { return }
        gestionnaire.deviceMotionUpdateInterval = 1.0 / 30
        gestionnaire.startDeviceMotionUpdates(to: .main) { [weak self] mouvement, _ in
            guard let self, let m = mouvement, let moteur = self.moteur else { return }
            // La pesanteur pointe vers le bas du monde : le haut est son opposé.
            moteur.pencher(haut: (-m.gravity.x, -m.gravity.y, -m.gravity.z))
            moteur.secouer(ax: m.userAcceleration.x * 9.81, ay: m.userAcceleration.y * 9.81)
        }
    }

    func arreter() {
        gestionnaire.stopDeviceMotionUpdates()
        moteur?.inclCible = 0
    }
}

/// Les couleurs de la gourde, une série par thème (`couleursGourde`).
struct CouleursGourde {
    let ombre, verreHaut, verreBas, paroi, bordEau, plan, trait, traitInt, strie, biseau, refletBouchon: Color
    let eau: [Color], face: [Color], bouchon: [Color], bague: [Color]
    let lumiere: Double
    let sombre: Bool

    private static func c(_ hex: UInt32, _ a: Double = 1) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: a)
    }

    static func pour(sombre: Bool, atteint: Bool) -> CouleursGourde {
        let base: CouleursGourde = sombre
            ? CouleursGourde(ombre: c(0x000000, 0.6), verreHaut: c(0xFFFFFF, 0.075), verreBas: c(0xFFFFFF, 0.035), paroi: c(0x000000, 0.28), bordEau: c(0x00081A, 0.42), plan: c(0xBEEAFF, 0.45),
                             trait: c(0xFFFFFF, 0.36), traitInt: c(0xFFFFFF, 0.2), strie: c(0x000000, 0.4), biseau: c(0xFFFFFF, 0.2), refletBouchon: c(0xFFFFFF, 0.18),
                             eau: [c(0x93DDFF), c(0x3FB2F2), c(0x1A7ED4), c(0x0A3F86)], face: [c(0xAAE6FF, 0.7), c(0x46AFF0, 0.9)],
                             bouchon: [c(0x23272D), c(0x454B54), c(0x69707A), c(0x383D45), c(0x1D2025)], bague: [c(0x1D2025), c(0x41464E), c(0x25282D)], lumiere: 0.55, sombre: true)
            : CouleursGourde(ombre: c(0x10345C, 0.24), verreHaut: c(0xFFFFFF, 0.7), verreBas: c(0xE4F0F9, 0.6), paroi: c(0x264E76, 0.12), bordEau: c(0x03204A, 0.32), plan: c(0xFFFFFF, 0.8),
                             trait: c(0x163A60, 0.32), traitInt: c(0xFFFFFF, 0.8), strie: c(0x283446, 0.11), biseau: c(0xFFFFFF, 0.95), refletBouchon: c(0xFFFFFF, 0.75),
                             eau: [c(0xA3E6FF), c(0x52C0F7), c(0x2290E2), c(0x0D58AD)], face: [c(0xE8F8FF, 0.95), c(0x78CDFA, 0.95)],
                             bouchon: [c(0xBFC5CE), c(0xECEFF3), c(0xFFFFFF), c(0xDDE1E6), c(0xADB4BE)], bague: [c(0xB4BBC5), c(0xE7EBEF), c(0xBEC5CE)], lumiere: 0.95, sombre: false)
        guard atteint else { return base }
        return CouleursGourde(ombre: base.ombre, verreHaut: base.verreHaut, verreBas: base.verreBas, paroi: base.paroi, bordEau: base.bordEau, plan: base.plan,
                              trait: sombre ? c(0x34D399, 0.75) : c(0x10B981, 0.7), traitInt: base.traitInt, strie: base.strie, biseau: base.biseau, refletBouchon: base.refletBouchon,
                              eau: base.eau, face: base.face, bouchon: base.bouchon, bague: base.bague, lumiere: base.lumiere, sombre: sombre)
    }
}

extension MoteurGourde {
    /// Dessine la gourde (`dessinerGourde`), dans un repère de 60 × 86 décalé par les marges.
    func dessiner(_ contexte: GraphicsContext, now: Double, sombre: Bool) {
        let C = CouleursGourde.pour(sombre: sombre, atteint: atteint)
        let k = C.lumiere
        func blanc(_ a: Double) -> Color { Color.white.opacity(a * k) }
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        func lineaire(_ couleurs: [(Double, Color)], de a: CGPoint, a b: CGPoint) -> GraphicsContext.Shading {
            .linearGradient(Gradient(stops: couleurs.map { .init(color: $0.1, location: $0.0) }), startPoint: a, endPoint: b)
        }
        func trait(_ l: Double) -> StrokeStyle { StrokeStyle(lineWidth: l, lineCap: .round, lineJoin: .round) }
        var ctx = contexte
        ctx.translateBy(x: Self.marges.cote, y: Self.marges.haut)
        let ext = Self.exterieur, int = Self.interieur

        // 1. Ombre portée, douce et aplatie.
        do {
            var o = ctx
            o.translateBy(x: 30, y: 85.2); o.scaleBy(x: 1, y: 0.17)
            o.fill(Path(ellipseIn: CGRect(x: -21, y: -21, width: 42, height: 42)),
                   with: .radialGradient(Gradient(colors: [C.ombre, Color.black.opacity(0)]), center: .zero, startRadius: 0, endRadius: 21))
        }
        // 2. Le verre, derrière l'eau.
        ctx.fill(ext, with: lineaire([(0, C.verreHaut), (1, C.verreBas)], de: pt(0, 19), a: pt(0, 84)))
        ctx.fill(ext, with: lineaire([(0, C.paroi), (0.16, .clear), (0.84, .clear), (1, C.paroi)], de: pt(11, 0), a: pt(49, 0)))

        // 3. L'eau.
        let ySurf = Self.ySurface(part), pts = surface(ySurf), haut: Double = pts.map { Double($0.y) }.min() ?? ySurf
        func courbe(_ p: inout Path, _ pts: [CGPoint]) {
            if pts.count > 2 {
                for i in 1..<(pts.count - 1) { p.addQuadCurve(to: CGPoint(x: (pts[i].x + pts[i + 1].x) / 2, y: (pts[i].y + pts[i + 1].y) / 2), control: pts[i]) }
            }
            if let dernier = pts.last { p.addLine(to: dernier) }
        }
        do {
            var e = ctx
            e.clip(to: int)
            var eau = Path()
            eau.move(to: pt(Self.xg - 2, 92)); eau.addLine(to: pt(Self.xg - 2, Double(pts[0].y))); eau.addLine(to: pts[0])
            courbe(&eau, pts)
            eau.addLine(to: pt(Self.xd + 2, Double(pts[Self.n].y))); eau.addLine(to: pt(Self.xd + 2, 92)); eau.closeSubpath()
            e.fill(eau, with: lineaire([(0, C.eau[0]), (0.13, C.eau[1]), (0.55, C.eau[2]), (1, C.eau[3])], de: pt(0, haut - 1), a: pt(0, 82)))
            do {
                var d = e
                d.clip(to: eau)
                // La bouteille est ronde : l'eau s'assombrit contre les parois, s'éclaire au milieu.
                d.fill(Path(CGRect(x: 0, y: haut - 3, width: 60, height: 92)),
                       with: lineaire([(0, C.bordEau), (0.24, .clear), (0.46, Color.white.opacity(0.08)), (0.7, .clear), (1, C.bordEau)], de: pt(Self.xg, 0), a: pt(Self.xd, 0)))
                // Des reflets de lumière qui dansent au fond (caustiques).
                let sec = t / 1000
                for i in 0..<5 {
                    let cx = 16 + Double(i) * 7 + 2.2 * sin(sec * (0.55 + Double(i) * 0.12) + Double(i) * 1.7)
                    let cy = 77.5 - Double(i % 2) * 2.4 + 0.7 * sin(sec * 0.8 + Double(i) * 2.1)
                    if cy < haut + 5 { continue }
                    let r = 3.6 + 1.4 * sin(sec * 0.7 + Double(i))
                    var c = d
                    c.translateBy(x: cx, y: cy); c.scaleBy(x: 1, y: 0.3)
                    c.fill(Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r)),
                           with: .radialGradient(Gradient(colors: [Color.white.opacity(0.26), Color.white.opacity(0)]), center: .zero, startRadius: 0, endRadius: r))
                }
                // Les bulles : un fin cercle clair, un point de lumière en haut à gauche.
                for b in bulles {
                    let cercle = Path(ellipseIn: CGRect(x: b.x - b.r, y: b.y - b.r, width: 2 * b.r, height: 2 * b.r))
                    d.fill(cercle, with: .color(Color.white.opacity(0.13)))
                    d.stroke(cercle, with: .color(Color.white.opacity(0.65)), lineWidth: 0.35)
                    let r2 = b.r * 0.26
                    d.fill(Path(ellipseIn: CGRect(x: b.x - b.r * 0.35 - r2, y: b.y - b.r * 0.38 - r2, width: 2 * r2, height: 2 * r2)), with: .color(Color.white.opacity(0.85)))
                }
            }
            // La surface vue un peu d'en haut : une face claire entre le bord du fond et le bord de devant, puis le liseré du ménisque.
            var ligne = Path()
            ligne.move(to: pts[0]); courbe(&ligne, pts)
            if part > 0.01 {
                let prof = min(3.4, (Self.vide - ySurf) * 0.5)
                let fond = pts.map { p -> CGPoint in CGPoint(x: p.x, y: Double(p.y) - prof * sin(Double.pi * (Double(p.x) - Self.xg) / (Self.xd - Self.xg))) }
                var face = Path()
                face.move(to: pts[0]); courbe(&face, fond)
                for i in stride(from: Self.n, through: 0, by: -1) { face.addLine(to: pts[i]) }
                face.closeSubpath()
                e.fill(face, with: lineaire([(0, C.face[0]), (1, C.face[1])], de: pt(0, haut - prof), a: pt(0, haut + 1)))
                var bord = Path()
                bord.move(to: fond[0]); courbe(&bord, fond)
                e.stroke(bord, with: .color(C.plan), lineWidth: 0.5)
            }
            e.stroke(ligne, with: lineaire([(0, Color.white.opacity(0.25)), (0.16, Color.white.opacity(0.95)), (0.84, Color.white.opacity(0.95)), (1, Color.white.opacity(0.25))], de: pt(Self.xg, 0), a: pt(Self.xd, 0)),
                     style: trait(0.75))
            // Les gouttes lancées par le filet, au-dessus de la surface.
            for d in gouttes {
                e.fill(Path(ellipseIn: CGRect(x: d.x - d.r, y: d.y - d.r, width: 2 * d.r, height: 2 * d.r)),
                       with: .radialGradient(Gradient(stops: [.init(color: .white, location: 0), .init(color: C.eau[1], location: 0.35), .init(color: C.eau[2], location: 1)]),
                                             center: pt(d.x - d.r * 0.3, d.y - d.r * 0.3), startRadius: 0, endRadius: d.r * 1.4))
            }
        }

        // 4. Le filet qui coule, du haut jusqu'à la surface.
        if let a = anim, a.ajout, now - a.t0 >= 140, a.finQueue == nil {
            let hauteP = a.queue ?? Self.source
            let basse = min(a.impact != nil ? Double.infinity : a.tete, ySurf + 1.2)
            if basse - hauteP > 0.6 {
                func larg(_ y: Double) -> Double { 3.3 - 1.1 * min(1, max(0, (y - Self.source) / 95)) }
                func centre(_ y: Double) -> Double { Self.x0 + 0.32 * sin(now / 60 + y * 0.4) * min(1, max(0, (y - Self.source) / 30)) }
                var gauchePts: [CGPoint] = [], droitePts: [CGPoint] = []
                var y = hauteP
                while y < basse { gauchePts.append(pt(centre(y) - larg(y) / 2, y)); droitePts.insert(pt(centre(y) + larg(y) / 2, y), at: 0); y += 2.5 }
                if let premier = gauchePts.first {
                    let lb = larg(basse), xb = centre(basse)
                    var f = Path()
                    f.move(to: premier)
                    for p in gauchePts { f.addLine(to: p) }
                    f.addLine(to: pt(xb - lb / 2, basse)); f.addQuadCurve(to: pt(xb + lb / 2, basse), control: pt(xb, basse + lb * 0.7))
                    for p in droitePts { f.addLine(to: p) }
                    f.closeSubpath()
                    ctx.fill(f, with: lineaire([(0, Color(.sRGB, red: 150 / 255, green: 220 / 255, blue: 1, opacity: 0)), (0.18, Color(.sRGB, red: 120 / 255, green: 208 / 255, blue: 1, opacity: 0.85)), (1, C.eau[1])],
                                               de: pt(0, Self.source), a: pt(0, ySurf)))
                    // Un reflet continu le long du filet, qui scintille doucement.
                    var reflet = Path()
                    var yr = hauteP + 1.5
                    var premierPoint = true
                    while yr < basse - 1 {
                        let p = pt(centre(yr) - larg(yr) * 0.22, yr)
                        if premierPoint { reflet.move(to: p); premierPoint = false } else { reflet.addLine(to: p) }
                        yr += 2
                    }
                    ctx.stroke(reflet, with: lineaire([(0, Color.white.opacity(0)), (0.25, Color.white.opacity(0.55 + 0.25 * sin(now / 90))), (1, Color.white.opacity(0.35))], de: pt(0, hauteP), a: pt(0, basse)),
                               style: trait(0.6))
                    // À l'impact : une couronne d'écume qui palpite.
                    if a.impact != nil && basse >= ySurf {
                        let r = 2.6 + 0.9 * sin(now / 55)
                        var c = ctx
                        c.translateBy(x: centre(ySurf), y: ySurf + 0.4); c.scaleBy(x: 1, y: 0.32)
                        c.fill(Path(ellipseIn: CGRect(x: -(r + 1.6), y: -(r + 1.6), width: 2 * (r + 1.6), height: 2 * (r + 1.6))),
                               with: .radialGradient(Gradient(stops: [.init(color: Color.white.opacity(0.75), location: 0), .init(color: Color.white.opacity(0.35), location: 0.6), .init(color: Color.white.opacity(0), location: 1)]),
                                                     center: .zero, startRadius: r * 0.3, endRadius: r + 1.6))
                    }
                }
            }
        }

        // 5. Le verre, devant : ses bords accrochent la lumière, de longs reflets.
        do {
            var v = ctx
            v.clip(to: ext)
            v.fill(Path(CGRect(x: 0, y: 17, width: 60, height: 70)),
                   with: lineaire([(0, blanc(0.6)), (0.06, blanc(0.15)), (0.13, Color.white.opacity(0)), (0.87, Color.white.opacity(0)), (0.94, blanc(0.13)), (1, blanc(0.5))], de: pt(11, 0), a: pt(49, 0)))
            // Objectif atteint : un éclat de lumière traverse la bouteille.
            let dEclat = now - eclat
            if eclat > 0 && dEclat < 1100 {
                var e = v
                e.translateBy(x: -20 + 100 * Self.adoucir(dEclat / 1100), y: 0)
                e.concatenate(CGAffineTransform(a: 1, b: 0, c: -0.35, d: 1, tx: 0, ty: 0))
                e.fill(Path(CGRect(x: -8, y: 0, width: 16, height: 100)),
                       with: lineaire([(0, Color.white.opacity(0)), (0.5, Color.white.opacity(0.75)), (1, Color.white.opacity(0))], de: pt(-8, 0), a: pt(8, 0)))
            }
        }
        ctx.stroke(ext, with: .color(C.trait), style: trait(0.9))
        ctx.stroke(Self.bordInterieur, with: .color(C.traitInt), style: trait(0.55))
        func reflet(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ l: Double, _ opacite: Double) {
            var p = Path()
            p.move(to: pt(x1, y1)); p.addLine(to: pt(x2, y2))
            ctx.stroke(p, with: lineaire([(0, Color.white.opacity(0)), (0.2, blanc(opacite)), (0.75, blanc(opacite * 0.8)), (1, Color.white.opacity(0))], de: pt(x1, y1), a: pt(x2, y2)), style: trait(l))
        }
        reflet(14.6, 38, 14.6, 52, 4, 0.22)      // le halo du grand reflet, au-dessus de la taille
        reflet(14.6, 38, 14.6, 52, 1.8, 0.9)     // le grand reflet, à gauche
        reflet(15.4, 64, 14.6, 79, 1.4, 0.55)    // sa suite, sous la taille
        reflet(46.6, 40, 46.6, 52, 0.9, 0.5)     // le liseré, à droite
        reflet(46.6, 66, 46.6, 77, 0.9, 0.4)
        // Les graduations : un quart, la moitié, trois quarts de l'objectif.
        for q in [0.25, 0.5, 0.75] {
            let y = Self.ySurface(q)
            var p = Path()
            p.move(to: pt(q == 0.5 ? 39.5 : 41.5, y)); p.addLine(to: pt(44.6, y))
            ctx.stroke(p, with: .color(C.trait), style: trait(0.6))
        }
        reflet(25.3, 20.2, 25.3, 23.8, 0.8, 0.7)  // le col
        var epaule = Path()
        epaule.move(to: pt(13.4, 35)); epaule.addCurve(to: pt(24.4, 26.6), control1: pt(13.8, 30.4), control2: pt(18.8, 28.6))
        ctx.stroke(epaule, with: lineaire([(0, blanc(0.05)), (0.5, blanc(0.75)), (1, blanc(0.1))], de: pt(14, 37), a: pt(25, 27)), style: trait(1.1))
        var fond = Path()
        fond.move(to: pt(17, 82.1)); fond.addQuadCurve(to: pt(43, 82.1), control: pt(30, 83.2))
        ctx.stroke(fond, with: .color(blanc(0.4)), style: trait(0.8))

        // 6. La bague du col, puis le bouchon (dévissé et posé de côté pendant le versement).
        func cylindre(_ x0: Double, _ x1: Double, _ couleurs: [Color]) -> GraphicsContext.Shading {
            lineaire(couleurs.enumerated().map { (Double($0.offset) / Double(couleurs.count - 1), $0.element) }, de: pt(x0, 0), a: pt(x1, 0))
        }
        var bague = Path()
        bague.move(to: pt(22.3, 17.5)); bague.addLine(to: pt(37.7, 17.5)); bague.addQuadCurve(to: pt(38.5, 18.3), control: pt(38.5, 17.5)); bague.addLine(to: pt(38.5, 19.1))
        bague.addQuadCurve(to: pt(37.7, 19.9), control: pt(38.5, 19.9)); bague.addLine(to: pt(22.3, 19.9)); bague.addQuadCurve(to: pt(21.5, 19.1), control: pt(21.5, 19.9)); bague.addLine(to: pt(21.5, 18.3))
        bague.addQuadCurve(to: pt(22.3, 17.5), control: pt(21.5, 17.5))
        ctx.fill(bague, with: cylindre(21.5, 38.5, C.bague))
        let e = Self.adoucir(bouchon)
        do {
            var b = ctx
            b.translateBy(x: 30 + 15 * e, y: 10.75 - 12 * e)
            b.rotate(by: .radians(0.55 * e))
            var corps = Path()
            corps.move(to: pt(-7.6, -6.75)); corps.addLine(to: pt(7.6, -6.75)); corps.addQuadCurve(to: pt(9.9, -4.45), control: pt(9.9, -6.75)); corps.addLine(to: pt(9.9, 5.55))
            corps.addQuadCurve(to: pt(8.7, 6.75), control: pt(9.9, 6.75)); corps.addLine(to: pt(-8.7, 6.75)); corps.addQuadCurve(to: pt(-9.9, 5.55), control: pt(-9.9, 6.75)); corps.addLine(to: pt(-9.9, -4.45))
            corps.addQuadCurve(to: pt(-7.6, -6.75), control: pt(-9.9, -6.75)); corps.closeSubpath()
            // Bouchon de gourde de sport : une anse pour la porter, un bec pour boire.
            var anse = Path()
            anse.move(to: pt(-5.4, -6.4)); anse.addCurve(to: pt(5.4, -6.4), control1: pt(-5.4, -13.2), control2: pt(5.4, -13.2))
            b.stroke(anse, with: cylindre(-6, 6, C.bouchon), style: trait(1.7))
            var reflAnse = Path()
            reflAnse.move(to: pt(-4.9, -7.6)); reflAnse.addCurve(to: pt(1.8, -11.6), control1: pt(-4.6, -11.6), control2: pt(0, -12.2))
            b.stroke(reflAnse, with: .color(C.refletBouchon), style: trait(0.5))
            var bec = Path()
            bec.move(to: pt(-3.3, -6.75)); bec.addLine(to: pt(-2.6, -9.2)); bec.addQuadCurve(to: pt(2.6, -9.2), control: pt(0, -10)); bec.addLine(to: pt(3.3, -6.75)); bec.closeSubpath()
            b.fill(bec, with: cylindre(-3.3, 3.3, C.bouchon))
            b.fill(corps, with: cylindre(-9.9, 9.9, C.bouchon))
            do {
                var m = b
                m.clip(to: corps)
                // Le moletage : de fines stries, qui défilent quand on le dévisse.
                var x = -9.9 + (e * 9).truncatingRemainder(dividingBy: 1.15)
                var stries = Path()
                while x <= 9.9 { stries.move(to: pt(x, -4.2)); stries.addLine(to: pt(x, 6.1)); x += 1.15 }
                m.stroke(stries, with: .color(C.strie), style: trait(0.45))
                var lum = Path()
                lum.move(to: pt(-6.4, -5)); lum.addLine(to: pt(-6.4, 5.9))
                m.stroke(lum, with: .color(C.refletBouchon), style: trait(1.1))
            }
            var biseau = Path()
            biseau.move(to: pt(-7.8, -6.1)); biseau.addLine(to: pt(7.8, -6.1))
            b.stroke(biseau, with: .color(C.biseau), style: trait(0.7))
            var ombre = Path()
            ombre.move(to: pt(-9.2, 6.4)); ombre.addLine(to: pt(9.2, 6.4))
            b.stroke(ombre, with: .color(Color.black.opacity(0.18)), style: trait(0.7))
        }

        // 7. Objectif atteint : la pastille verte, qui apparaît en rebondissant.
        if ok > 0.02 {
            var p = ctx
            p.translateBy(x: 47.5, y: 79.5); p.scaleBy(x: ok, y: ok)
            p.fill(Path(ellipseIn: CGRect(x: -7.4, y: -7.4, width: 14.8, height: 14.8)), with: .color(C.sombre ? Color(.sRGB, red: 28 / 255, green: 28 / 255, blue: 30 / 255) : .white))
            p.fill(Path(ellipseIn: CGRect(x: -6.2, y: -6.2, width: 12.4, height: 12.4)), with: .color(Color(.sRGB, red: 16 / 255, green: 185 / 255, blue: 129 / 255)))
            var coche = Path()
            coche.move(to: pt(-2.7, 0)); coche.addLine(to: pt(-0.6, 2.1)); coche.addLine(to: pt(3, -1.8))
            p.stroke(coche, with: .color(.white), style: trait(1.6))
        }
    }
}

/// La gourde à l'écran : elle s'anime tant qu'elle est visible (hors mouvement réduit, où elle reste une image fixe).
struct VueGourde: View {
    let moteur: MoteurGourde
    @Environment(\.colorScheme) private var schema
    @Environment(\.accessibilityReduceMotion) private var sansMouvement
    @Environment(\.scenePhase) private var phase

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: sansMouvement || phase != .active)) { ligne in
            Canvas { contexte, taille in
                let echelle = min(Double(taille.width) / MoteurGourde.largeur, Double(taille.height) / MoteurGourde.hauteur)
                var c = contexte
                c.translateBy(x: (Double(taille.width) - MoteurGourde.largeur * echelle) / 2, y: (Double(taille.height) - MoteurGourde.hauteur * echelle) / 2)
                c.scaleBy(x: echelle, y: echelle)
                let now = ligne.date.timeIntervalSinceReferenceDate * 1000
                if sansMouvement { moteur.t = 0 } else { moteur.avancer(now) }
                moteur.dessiner(c, now: now, sombre: schema == .dark)
            }
        }
        .aspectRatio(MoteurGourde.largeur / MoteurGourde.hauteur, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
