import SwiftUI
import UIKit
import CoreMotion
import AskesisCoeur

/// La gourde de l'hydratation, à l'encre comme la chaussure et Hector, animée image par image. L'eau monte avec ce qui a été bu, sa
/// surface est une vraie simulation (une rangée de ressorts qui se tirent : une éclaboussure fait des ondes qui rebondissent sur les
/// parois), elle penche avec le téléphone et clapote quand on le secoue. Quand on ajoute de l'eau, le bouchon se dévisse, un filet tombe
/// en accélérant et frappe la surface (ondes, gouttes, bulles), le niveau monte, puis le bouchon revient (le versement lui-même :
/// `VersementEau`, dans le cœur, où plusieurs appuis de suite font une seule montée sans arrêt). Retirer de l'eau coupe le filet : le
/// niveau descend, c'est tout. Après quelques secondes de calme, la houle s'éteint et la gourde dort : plus rien ne se redessine (la
/// batterie), jusqu'à ce que l'eau change ou que le téléphone bouge.
/// Repère : le coin haut gauche de la gourde (60 × 86), la toile déborde au-dessus (le filet) et autour (l'ombre).
final class MoteurGourde {
    static let vide = VersementEau.vide, x0 = 30.0, source = VersementEau.source
    static let n = 36, xg = 11.6, xd = 48.4
    static let marges = (haut: 24.0, cote: 8.0, bas: 8.0)
    static let largeur = 60 + 2 * marges.cote, hauteur = 86 + marges.haut + marges.bas

    struct Goutte { var x, y, vx, vy, r: Double }
    struct Bulle { var x, y, r, vy, phase: Double }

    var part = 0.04, cible = 0.04, vPart = 0.0
    var h = [Double](repeating: 0, count: n + 1), v = [Double](repeating: 0, count: n + 1)
    private var gauche = [Double](repeating: 0, count: n + 1), droite = [Double](repeating: 0, count: n + 1)
    var incl = 0.0, vIncl = 0.0, inclTel = 0.0, vTel = 0.0, inclCible = 0.0
    var gouttes: [Goutte] = [], bulles: [Bulle] = []
    var bouchon = 0.0, eclat = 0.0, ok = 0.0, vOk = 0.0
    var t = 0.0
    var atteint = false
    /// Le versement (ou le retrait) en cours.
    var anim: VersementEau?
    private var chocSuivant = 0.0, goutteSuivante = 0.0, bulleSuivante = 0.0
    private var dernier = 0.0, reste = 0.0
    /// L'horloge de la houle : elle s'arrête pendant le sommeil, l'eau reprend où elle en était. `vie` : la force de la houle, de 0 à 1.
    private var houle = 0.0, vie = 1.0, calme = 0.0
    private(set) var dort = false
    /// Prévenu quand la gourde s'endort ou se réveille.
    var sommeil: ((Bool) -> Void)?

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

    static func ySurface(_ part: Double) -> Double { VersementEau.surface(part) }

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
        let sec = houle / 1000, pente = incl + inclTel, yMilieu = pivot(ySurf, pente)
        return (0...Self.n).map { i in
            let x = Self.xg + (Self.xd - Self.xg) * Double(i) / Double(Self.n)
            let onde = (0.42 * sin(x * 0.21 + sec * 1.6) + 0.26 * sin(x * 0.47 - sec * 2.3 + 1.3) + 0.12 * sin(x * 0.93 + sec * 3.1)) * vie
            let menisque = -0.75 * (exp(-(x - Self.xg) / 1.3) + exp(-(Self.xd - x) / 1.3))
            return CGPoint(x: x, y: yMilieu + pente * (x - Self.x0) + h[i] + onde + menisque)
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
        // Le bouchon : dévissé tant que de l'eau tombe, puis il revient.
        bouchon = anim?.ouvert == true ? min(1, bouchon + 0.09) : max(0, bouchon - 0.07)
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

    // MARK: Le sommeil

    /// Un téléphone tenu tremble toujours un peu : en dessous de cet écart (moins de deux degrés), l'eau ne bouge pas pour ça.
    private static let tremblement = 0.03

    /// Plus rien ne bouge, à part la houle.
    private var immobile: Bool {
        anim == nil && gouttes.isEmpty && bulles.isEmpty && bouchon == 0 && ok == (atteint ? 1 : 0) && (eclat == 0 || t - eclat > 1200)
            && abs(cible - part) < 0.002 && abs(vPart) < 0.0005 && abs(incl) < 0.02 && abs(inclTel - inclCible) < Self.tremblement
            && zip(h, v).allSatisfy { abs($0) < 0.06 && abs($1) < 0.03 }
    }

    /// Trois secondes de calme, puis la houle s'éteint en quatre ; elle revient aussitôt que l'eau bouge.
    private func somnoler(_ dt: Double) {
        guard immobile else {
            calme = 0
            vie = min(1, vie + dt / 500)
            return
        }
        calme += dt
        if calme > 3000 { vie = max(0, vie - dt / 4000) }
        if vie == 0 && !dort {
            dort = true
            sommeil?(true)
        }
    }

    private func reveiller() {
        calme = 0
        guard dort else { return }
        dort = false
        sommeil?(false)
    }

    /// Avance la simulation jusqu'à `now` (millisecondes).
    func avancer(_ now: Double) {
        let dt = dernier > 0 ? min(100, now - dernier) : 16.7
        dernier = now
        t = now
        houle += dt
        somnoler(dt)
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
        reveiller()
    }

    /// Verse ou retire de l'eau : `avantMl` → `apresMl` (`verserGourde`).
    func verser(avantMl: Double, apresMl: Double, quota: Double, now: Double) {
        guard avantMl != apresMl else { return }
        var a = anim ?? VersementEau(part: part, ml: avantMl, quota: quota)
        a.viser(ml: apresMl, quota: quota, now: now, bouchon: bouchon)
        anim = a
        reveiller()
    }

    /// Le total noté a changé ailleurs que sur + et − : le niveau suit, sans filet.
    func suivre(ml: Double, quota: Double, atteint nouveau: Bool, now: Double) {
        guard var a = anim else {
            atteint = nouveau
            niveau(VersementEau.part(ml, quota), immediat: false)
            return
        }
        guard a.ml != ml || a.quota != quota else { return }
        a.viser(ml: ml, quota: quota, now: now, bouchon: bouchon, filet: false)
        anim = a
    }

    /// Sans animation : le niveau du total noté, rien qui coule.
    func poser(_ nouvelle: Double, atteint nouveau: Bool) {
        anim = nil
        t = 0; houle = 0; vie = 1; part = nouvelle; cible = nouvelle; vPart = 0; bouchon = 0
        atteint = nouveau; ok = nouveau ? 1 : 0; vOk = 0
    }

    func arreter() {
        anim = nil
        vPart = 0
    }

    private func etapeVersement(_ now: Double) {
        guard var a = anim else { return }
        let impacts = a.avancer(now)
        part = a.part; vPart = 0; cible = a.vers
        let ySurf = Self.ySurface(part)
        if let debut = a.retrait, now - debut < 80 { vIncl += 0.004 }
        for _ in 0..<impacts {
            impulsion(Self.x0, 2.4)
            lancerGouttes(ySurf, 5)
        }
        // Sous le filet : la surface frappée, des gouttes, des bulles qui plongent puis remontent.
        if a.filets.contains(where: \.verse) {
            if now >= chocSuivant { impulsion(Self.x0 + (Double.random(in: 0..<1) - 0.5) * 2, 0.7); chocSuivant = now + 90 }
            if now >= goutteSuivante { lancerGouttes(ySurf, 1); goutteSuivante = now + 110 }
            if now >= bulleSuivante {
                bulles.append(Bulle(x: Self.x0 + (Double.random(in: 0..<1) - 0.5) * 5, y: ySurf + 2, r: 0.5 + Double.random(in: 0..<1) * 0.8, vy: 0.5 + Double.random(in: 0..<1) * 0.5, phase: Double.random(in: 0..<6)))
                bulleSuivante = now + 70
            }
        }
        guard a.calme else { anim = a; return }
        // L'eau a fini de couler : un éclat traverse la gourde si l'objectif vient d'être atteint.
        let nouveau = a.quota > 0 && a.ml >= a.quota
        if nouveau && !atteint { eclat = t }
        atteint = nouveau
        anim = nil
    }

    // MARK: Les capteurs

    /// Le haut du monde, vu dans le repère de l'appareil (x à droite, y vers son haut, z hors de l'écran).
    func pencher(haut: (x: Double, y: Double, z: Double)) {
        // À plat (le haut sort de l'écran) ou à l'envers : l'effet s'efface.
        let poids = max(0, min(1, (haut.y - 0.12) / 0.3))
        inclCible = poids == 0 ? 0 : poids * max(-1.1, min(1.1, haut.x / max(haut.y, 0.12)))
        if abs(inclTel - inclCible) > Self.tremblement { reveiller() }
    }

    /// Une secousse : l'eau, en retard sur la bouteille, monte du côté opposé au mouvement.
    func secouer(ax: Double, ay: Double) {
        if abs(ax) > 0.8 { vIncl += max(-0.012, min(0.012, ax * 0.0012)); reveiller() }
        if abs(ay) > 1.2 { impulsion(Self.xg + Double.random(in: 0..<1) * (Self.xd - Self.xg), max(-1, min(1, ay * 0.12))); reveiller() }
    }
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
            // Endormie, la gourde n'a besoin que d'un coup d'œil de temps en temps.
            let rythme = moteur.dort ? 0.15 : 1.0 / 30
            if self.gestionnaire.deviceMotionUpdateInterval != rythme { self.gestionnaire.deviceMotionUpdateInterval = rythme }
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

extension MoteurGourde {
    /// L'eau, en aplat ; sa surface vue un peu d'en haut, plus claire.
    private static let bleu = Color(uiColor: UIColor(hexa: 0x4FA6C0)), clair = Color(uiColor: UIColor(hexa: 0xB0D7E3))

    /// Un trait de pinceau le long d'une ligne : fin à ses deux bouts, `plein` au milieu.
    private static func pinceau(_ ligne: [CGPoint], fin: Double, plein: Double) -> Path {
        var dessus: [CGPoint] = [], dessous: [CGPoint] = []
        for (i, m) in ligne.enumerated() {
            let demi: Double = (fin + (plein - fin) * sin(Double.pi * Double(i) / Double(max(1, ligne.count - 1)))) / 2
            dessus.append(CGPoint(x: Double(m.x), y: Double(m.y) - demi))
            dessous.append(CGPoint(x: Double(m.x), y: Double(m.y) + demi))
        }
        var p = Path()
        p.addLines(dessus + dessous.reversed())
        p.closeSubpath()
        return p
    }

    /// Dessine la gourde dans un repère de 60 × 86 décalé par les marges, à l'encre comme la chaussure : le papier et l'eau, sa
    /// surface, ses bulles et le filet cernés d'un trait, puis les images de l'encre (la bouteille, sa bague corail, le bouchon) qui
    /// viennent de `Dessins/gourde`. Les mêmes couleurs en clair et en sombre.
    func dessiner(_ contexte: GraphicsContext, now: Double) {
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        func rond(_ x: Double, _ y: Double, _ r: Double, _ plat: Double = 1) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r * plat, width: 2 * r, height: 2 * r * plat)) }
        func trait(_ l: Double) -> StrokeStyle { StrokeStyle(lineWidth: l, lineCap: .round, lineJoin: .round) }
        /// Du haut du filet, où il naît, à la couleur pleine.
        func naissant(_ c: Color) -> GraphicsContext.Shading {
            .linearGradient(Gradient(stops: [.init(color: c.opacity(0), location: 0), .init(color: c, location: 0.16), .init(color: c, location: 1)]), startPoint: pt(0, Self.source), endPoint: pt(0, Self.vide))
        }
        var ctx = contexte
        ctx.translateBy(x: Self.marges.cote, y: Self.marges.haut)

        // 1. L'ombre pleine, puis le papier.
        ctx.fill(Self.exterieur.applying(CGAffineTransform(translationX: 0, y: 2.6)), with: .color(Pastel.sable.ombre))
        ctx.fill(Self.exterieur, with: .color(Encre.papier))

        // 2. L'eau, un peu décalée vers la droite, comme une couleur imprimée : un liseré de papier reste dans la lumière.
        let ySurf = Self.ySurface(part), pts = surface(ySurf), haut: Double = pts.map { Double($0.y) }.min() ?? ySurf
        do {
            var e = ctx
            e.clip(to: Self.interieur)
            var eau = Path()
            eau.move(to: pt(Self.xg - 3, 92))
            eau.addLine(to: pt(Self.xg - 3, Double(pts[0].y)))
            for p in pts { eau.addLine(to: p) }
            eau.addLine(to: pt(Self.xd + 3, Double(pts[Self.n].y)))
            eau.addLine(to: pt(Self.xd + 3, 92))
            eau.closeSubpath()
            e.fill(eau.applying(CGAffineTransform(translationX: 0.7, y: 0)), with: .color(Self.bleu))
            let prof = min(3.2, (Self.vide - ySurf) * 0.5)
            let fond = pts.map { p -> CGPoint in pt(Double(p.x), Double(p.y) - prof * sin(Double.pi * (Double(p.x) - Self.xg) / (Self.xd - Self.xg))) }
            var face = Path()
            face.addLines(pts + fond.reversed())
            face.closeSubpath()
            e.fill(face, with: .color(Self.clair))
            e.fill(Self.pinceau(Array(fond.dropFirst(2).dropLast(2)), fin: 0.1, plein: 0.5), with: .color(Encre.noir))
            e.fill(Self.pinceau(pts, fin: 0.5, plein: 1.1), with: .color(Encre.noir))
            // Deux vaguelettes sous la surface, qui dérivent doucement, quand il y a assez d'eau pour elles.
            let sec = houle / 1000
            for (x, creux, l, seuil) in [(18.5, 6.0, 10.0, 11.0), (33.5, 9.4, 6.5, 15.0)] where Self.vide - ySurf > seuil {
                let cx = x + 1.3 * sin(sec * 0.5 + x), cy = ySurf + creux + 0.4 * sin(sec * 0.9 + x)
                let vague = (0...12).map { i -> CGPoint in
                    let u = Double(i) / 12
                    return pt(cx + (u - 0.5) * l, cy + 0.55 * sin(u * Double.pi * l / 5))
                }
                e.fill(Self.pinceau(vague, fin: 0.08, plein: 0.6), with: .color(Encre.noir))
            }
            for b in bulles where b.y > haut {
                e.fill(rond(b.x, b.y, b.r), with: .color(Encre.papier))
                e.stroke(rond(b.x, b.y, b.r), with: .color(Encre.noir), lineWidth: 0.5)
            }
        }

        // 3. Le goulot, vu quand le bouchon est ôté ; les filets qui coulent, du haut jusqu'à la surface (le nouveau suit la fin du
        // précédent) et les gouttes qu'ils lancent.
        if bouchon > 0.02 { ctx.fill(rond(Self.x0, 17.3, 7.6, 0.16), with: .color(Encre.noir)) }
        for filet in anim?.filets ?? [] where now >= filet.depart {
            // Coupé par un retrait, il s'efface.
            var ctx = ctx
            ctx.opacity = filet.opacite(now)
            let hauteP = filet.queue ?? Self.source, basse = min(filet.arrive ? Double.infinity : filet.tete, ySurf + 0.8)
            guard basse - hauteP > 0.6 else { continue }
            func demi(_ y: Double) -> Double { 1.9 - 0.55 * min(1, max(0, (y - Self.source) / 95)) }
            func centre(_ y: Double) -> Double { Self.x0 + 0.34 * sin(now / 60 + y * 0.4) * min(1, max(0, (y - Self.source) / 30)) }
            let ys = Array(stride(from: hauteP, to: basse, by: 2)) + [basse]
            let gauche = ys.map { pt(centre($0) - demi($0), $0) }, droite = ys.map { pt(centre($0) + demi($0), $0) }
            var f = Path()
            f.addLines(gauche)
            f.addQuadCurve(to: droite[droite.count - 1], control: pt(centre(basse), basse + demi(basse) * 1.4))
            for p in droite.reversed() { f.addLine(to: p) }
            f.closeSubpath()
            ctx.fill(f, with: naissant(Self.bleu))
            var bords = Path()
            bords.addLines(gauche)
            ctx.stroke(bords, with: naissant(Encre.noir), style: trait(0.6))
            bords = Path()
            bords.addLines(droite)
            ctx.stroke(bords, with: naissant(Encre.noir), style: trait(0.9))
            if !filet.arrive {
                var pointe = Path()
                pointe.move(to: gauche[gauche.count - 1])
                pointe.addQuadCurve(to: droite[droite.count - 1], control: pt(centre(basse), basse + demi(basse) * 1.4))
                ctx.stroke(pointe, with: naissant(Encre.noir), style: trait(0.8))
            } else if filet.verse {
                // À l'impact : une couronne qui palpite.
                let x = centre(ySurf), p = 1 + 0.22 * sin(now / 55)
                ctx.fill(rond(x, ySurf + 0.3, 3.4 * p, 0.3), with: .color(Encre.papier))
                for cote in [-1.0, 1] {
                    var crete = Path()
                    crete.move(to: pt(x + cote * 5.4 * p, ySurf + 0.7))
                    crete.addQuadCurve(to: pt(x + cote * 3.4, ySurf - 2 * p), control: pt(x + cote * 4, ySurf + 0.2))
                    crete.addQuadCurve(to: pt(x + cote * 2.2, ySurf + 0.4), control: pt(x + cote * 3, ySurf - 0.2))
                    ctx.fill(crete, with: .color(Self.clair))
                    ctx.stroke(crete, with: .color(Encre.noir), style: trait(0.6))
                }
            }
        }
        for d in gouttes {
            ctx.fill(rond(d.x, d.y, d.r * 1.15), with: .color(Self.bleu))
            ctx.stroke(rond(d.x, d.y, d.r * 1.15), with: .color(Encre.noir), lineWidth: 0.5)
        }

        // 4. Objectif atteint : un éclat traverse la bouteille.
        let depuis = now - eclat
        if eclat > 0 && depuis < 1100 {
            var e = ctx
            e.clip(to: Self.interieur)
            e.translateBy(x: -20 + 100 * VersementEau.adoucir(depuis / 1100), y: 0)
            e.concatenate(CGAffineTransform(a: 1, b: 0, c: -0.35, d: 1, tx: 0, ty: 0))
            e.fill(Path(CGRect(x: -6, y: 0, width: 9, height: 100)), with: .color(Encre.papier.opacity(0.85)))
            e.fill(Path(CGRect(x: 5, y: 0, width: 2.6, height: 100)), with: .color(Encre.papier.opacity(0.85)))
        }

        // 5. L'encre de la bouteille, puis le bouchon (dévissé et posé de côté pendant le versement).
        ctx.draw(Image("gourde-encre").interpolation(.high), in: CGRect(x: 0, y: 0, width: 60, height: 86))
        do {
            let e = VersementEau.adoucir(bouchon)
            var b = ctx
            b.translateBy(x: 30 + 15 * e, y: 10.6 - 12 * e)
            b.rotate(by: .radians(0.55 * e))
            b.draw(Image("gourde-bouchon").interpolation(.high), in: CGRect(x: -12, y: -14, width: 24, height: 22))
            // Ses crans : plus épais du côté de l'ombre, ils défilent quand on le dévisse.
            let pas = 1.93, glisse = (e * 9).truncatingRemainder(dividingBy: pas)
            for k in 0..<9 {
                let x = -7.7 + pas * Double(k) + glisse
                if x > 8.6 { continue }
                let l = 0.36 + 0.045 * (x + 7.7)
                var cran = Path()
                cran.move(to: pt(x, -3.6))
                cran.addQuadCurve(to: pt(x, 4.8), control: pt(x - l, 0.6))
                cran.addQuadCurve(to: pt(x, -3.6), control: pt(x + l, 0.6))
                b.fill(cran, with: .color(Encre.noir))
                b.stroke(cran, with: .color(Encre.noir), lineWidth: 0.18)
            }
        }

        // 6. Objectif atteint : la pastille olive, qui apparaît en rebondissant.
        if ok > 0.02 {
            var p = ctx
            p.translateBy(x: 47.6, y: 78.4)
            p.scaleBy(x: ok, y: ok)
            p.fill(rond(0, 0, 6.8), with: .color(Theme.olive))
            p.stroke(rond(0, 0, 6.8), with: .color(Encre.noir), lineWidth: 1.5)
            var coche = Path()
            coche.addLines([pt(-2.9, 0.1), pt(-0.7, 2.3), pt(3.1, -2.1)])
            p.stroke(coche, with: .color(Theme.surOlive), style: trait(1.7))
        }
    }
}

/// La gourde à l'écran : elle s'anime tant qu'elle est visible et que l'eau bouge (hors mouvement réduit, où elle reste une image
/// fixe).
struct VueGourde: View {
    let moteur: MoteurGourde
    /// Le total noté, dessiné tel quel quand les animations sont réduites.
    let part: Double
    let atteint: Bool
    @Environment(\.accessibilityReduceMotion) private var sansMouvement
    @Environment(\.scenePhase) private var phase
    @State private var dort = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: sansMouvement || dort || phase != .active)) { ligne in
            Canvas { contexte, taille in
                let echelle = min(Double(taille.width) / MoteurGourde.largeur, Double(taille.height) / MoteurGourde.hauteur)
                var c = contexte
                c.translateBy(x: (Double(taille.width) - MoteurGourde.largeur * echelle) / 2, y: (Double(taille.height) - MoteurGourde.hauteur * echelle) / 2)
                c.scaleBy(x: echelle, y: echelle)
                let now = ligne.date.timeIntervalSinceReferenceDate * 1000
                if sansMouvement { moteur.poser(part, atteint: atteint) } else { moteur.avancer(now) }
                moteur.dessiner(c, now: now)
            }
        }
        .aspectRatio(MoteurGourde.largeur / MoteurGourde.hauteur, contentMode: .fit)
        .accessibilityHidden(true)
        .onAppear {
            // Elle s'endort pendant qu'elle se dessine : l'écran l'apprend juste après.
            moteur.sommeil = { [weak moteur] oui in Task { @MainActor in dort = oui && moteur?.dort == true } }
            dort = moteur.dort
        }
    }
}
