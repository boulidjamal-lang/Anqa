import SwiftUI
import UIKit
import AskesisCoeur

/// Les couleurs du corps : le muscle visé (le corail de la cape d'Hector), puis un marbre chaud : le muscle au repos, la peau entre
/// les muscles, les cheveux.
enum CouleursCorps {
    static func cible(_ sombre: Bool) -> UIColor { UIColor(hexa: sombre ? 0xFF8A66 : 0xE2603C) }
    static func neutre(_ sombre: Bool) -> UIColor { UIColor(hexa: sombre ? 0x6A6056 : 0xEAE2D5) }
    static func peau(_ sombre: Bool) -> UIColor { UIColor(hexa: sombre ? 0x453D36 : 0xC2B7A6) }
    static func cheveux(_ sombre: Bool) -> UIColor { UIColor(hexa: sombre ? 0x2E2823 : 0x7D7162) }

    /// La force du relief : plus douce sur un corps clair (des ombres pleines le saliraient) et sur une vignette, où elles se
    /// mélangent. `finesse` : points de l'écran par unité de la planche.
    static func relief(_ sombre: Bool, finesse: Double) -> CGFloat {
        (sombre ? 1 : 0.74) * (0.7 + 0.3 * min(1, max(0, (finesse - 0.15) / 0.45)))
    }

    /// `color-mix(in srgb, a part%, b)`.
    static func melange(_ a: UIColor, part: Int, avec b: UIColor) -> UIColor {
        var (ra, ga, ba, aa) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0)), (rb, gb, bb, ab) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
        a.getRed(&ra, green: &ga, blue: &ba, alpha: &aa)
        b.getRed(&rb, green: &gb, blue: &bb, alpha: &ab)
        let p = CGFloat(part) / 100
        return UIColor(red: ra * p + rb * (1 - p), green: ga * p + gb * (1 - p), blue: ba * p + bb * (1 - p), alpha: 1)
    }

    /// Les muscles visés d'un programme : tous dans la couleur cible.
    static func vises(_ groupes: [String], sombre: Bool) -> [String: UIColor] {
        Dictionary(groupes.map { ($0, cible(sombre)) }, uniquingKeysWith: { a, _ in a })
    }

    /// Les muscles d'une séance : la couleur cible d'autant plus franche que les séries sont nombreuses (`couleursSeance`).
    static func seance(_ poids: [Carnet.PoidsGroupe], sombre: Bool) -> [String: UIColor] {
        var sortie: [String: UIColor] = [:]
        for p in poids where p.n > 0 { sortie[p.groupe] = melange(cible(sombre), part: Mannequin.partCible(series: p.n), avec: neutre(sombre)) }
        return sortie
    }
}

/// Le mannequin dessiné en image : une image par vue, gardée en mémoire (le même corps revient à chaque rafraîchissement).
@MainActor
enum RenduMannequin {
    private static let images: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 60
        return c
    }()
    private static var chemins: [String: CGPath] = [:]

    private static func cgPath(_ c: CheminSVG) -> CGPath {
        let p = CGMutablePath()
        for s in c.segments {
            switch s {
            case .deplacer(let x, let y): p.move(to: CGPoint(x: x, y: y))
            case .ligne(let x, let y): p.addLine(to: CGPoint(x: x, y: y))
            case .cubique(let x1, let y1, let x2, let y2, let x, let y): p.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: x1, y: y1), control2: CGPoint(x: x2, y: y2))
            case .fermer: p.closeSubpath()
            }
        }
        return p
    }

    private static func chemin(_ cle: String, _ c: CheminSVG) -> CGPath {
        if let deja = chemins[cle] { return deja }
        let p = cgPath(c)
        chemins[cle] = p
        return p
    }

    private static func hexa(_ c: UIColor) -> String {
        var (r, g, b, a) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "%02X%02X%02X", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()))
    }

    /// Ce qu'on montre du corps : tout, le buste, ou les jambes ; en vignette, le bas du buste s'estompe au lieu d'être tranché.
    enum Partie: Equatable {
        case entier
        case buste(Mannequin.Haut, vignette: Bool)
        case jambes
    }

    private static func cadre(_ partie: Partie, _ vue: Mannequin.Vue, _ femme: Bool, _ planche: Mannequin.Planche) -> Mannequin.Cadre? {
        switch partie {
        case .entier: return planche.cadres[vue]
        case .buste(let haut, _): return Mannequin.cadreDessine(jambes: false, haut: haut, vue: vue, femme: femme)
        case .jambes: return Mannequin.cadreDessine(jambes: true, haut: .torse, vue: vue, femme: femme)
        }
    }

    /// Le corps dans `taille`, comme un SVG « meet » : la peau, chaque muscle en aplat dans la couleur de son groupe, puis le
    /// relief par-dessus (`corps-homme-face`… : volume, fibres, creux entre les muscles, cheveux, visage — `Dessins/corps`), qui
    /// assombrit ou éclaircit ces couleurs sans les changer.
    static func image(femme: Bool, vue: Mannequin.Vue, partie: Partie, couleurs: [String: UIColor], sombre: Bool, taille: CGSize, echelle: CGFloat) -> UIImage? {
        guard taille.width > 1, taille.height > 1, let planche = Mannequin.planche(femme: femme), let entier = planche.cadres[vue],
              let zone = cadre(partie, vue, femme, planche), let silhouette = planche.silhouettes[vue], let muscles = planche.muscles[vue] else { return nil }
        let cle = [femme ? "f" : "h", vue.rawValue, "\(partie)", "\(Int(taille.width))x\(Int(taille.height))@\(echelle)", sombre ? "s" : "c",
                   couleurs.keys.sorted().map { "\($0)=\(hexa(couleurs[$0]!))" }.joined(separator: ";")].joined(separator: "|")
        if let image = images.object(forKey: cle as NSString) { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = echelle
        format.opaque = false
        format.preferredRange = .standard
        let rendu = UIGraphicsImageRenderer(size: taille, format: format).image { contexte in
            let g = contexte.cgContext
            let s = min(Double(taille.width) / zone.largeur, Double(taille.height) / zone.hauteur)
            g.translateBy(x: (Double(taille.width) - zone.largeur * s) / 2 - zone.x * s, y: (Double(taille.height) - zone.hauteur * s) / 2 - zone.y * s)
            g.scaleBy(x: s, y: s)
            let base = "\(femme ? "f" : "h")-\(vue.rawValue)"
            g.saveGState()
            // Les jambes seules : rien à côté (les mains y flotteraient).
            if partie == .jambes { g.clip(to: CGRect(x: zone.x, y: zone.y, width: zone.largeur, height: zone.hauteur)) }
            g.addPath(chemin(base + "-silhouette", silhouette))
            g.clip()
            let feuille = CGRect(x: entier.x, y: entier.y, width: entier.largeur, height: entier.hauteur)
            g.setFillColor(CouleursCorps.peau(sombre).cgColor)
            g.fill(feuille)
            let neutre = CouleursCorps.neutre(sombre)
            for (i, m) in muscles.enumerated() {
                g.setFillColor((m.slug == "hair" ? CouleursCorps.cheveux(sombre) : m.groupe.flatMap { couleurs[$0] } ?? neutre).cgColor)
                for (j, t) in m.traces.enumerated() {
                    g.addPath(chemin("\(base)-\(m.slug)-\(i)-\(j)", t))
                    g.fillPath()
                }
            }
            if let relief = UIImage(named: "corps-\(femme ? "femme" : "homme")-\(vue.rawValue)") {
                g.interpolationQuality = .high
                relief.draw(in: feuille, blendMode: .hardLight, alpha: CouleursCorps.relief(sombre, finesse: s * Double(echelle)))
            }
            g.restoreGState()
            // Là où le corps est coupé, il s'estompe : la taille au-dessus des jambes, le bas d'un buste en vignette.
            let fondu: (Double, Double)?
            switch partie {
            case .jambes: fondu = (zone.y, zone.y + 70)
            case .buste(_, vignette: true): fondu = (zone.y + zone.hauteur, zone.y + zone.hauteur - 120)
            default: fondu = nil
            }
            if let (debut, fin) = fondu,
               let degrade = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor.black.withAlphaComponent(0).cgColor, UIColor.black.cgColor] as CFArray, locations: [0, 1]) {
                g.setBlendMode(.destinationIn)
                g.drawLinearGradient(degrade, start: CGPoint(x: 0, y: debut), end: CGPoint(x: 0, y: fin), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
        }
        images.setObject(rendu, forKey: cle as NSString)
        return rendu
    }
}

/// Une vue du mannequin (face ou dos), muscles colorés par groupe.
struct FigureMannequin: View {
    let femme: Bool
    let vue: Mannequin.Vue
    var partie: RenduMannequin.Partie = .entier
    var couleurs: [String: UIColor] = [:]
    @Environment(\.colorScheme) private var schema
    @Environment(\.displayScale) private var echelle

    var body: some View {
        GeometryReader { g in
            if let image = RenduMannequin.image(femme: femme, vue: vue, partie: partie, couleurs: couleurs, sombre: schema == .dark,
                                                taille: CGSize(width: g.size.width.rounded(), height: g.size.height.rounded()), echelle: echelle) {
                Image(uiImage: image).resizable().frame(width: g.size.width, height: g.size.height)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Le corps d'un programme ou d'une séance, vu du côté où il travaille le plus, cadré sur le haut du corps ou les jambes
/// (`corpsGroupesSVG`) : les muscles visés allumés. Il se pose à droite d'une carte et s'efface vers le bas à gauche, là où elle écrit.
struct CorpsDesGroupes: View {
    let poids: [Carnet.PoidsGroupe]
    let femme: Bool
    var haut: Mannequin.Haut = .buste
    @Environment(\.colorScheme) private var schema

    var body: some View {
        let cadrage = Mannequin.cadrage(poids: poids.map { (groupe: $0.groupe, n: $0.n) }, haut: haut, femme: femme)
        FigureMannequin(femme: femme, vue: cadrage.vue, partie: cadrage.jambes ? .jambes : .buste(haut, vignette: false),
                        couleurs: CouleursCorps.vises(poids.map(\.groupe), sombre: schema == .dark))
            .mask {
                LinearGradient(stops: [.init(color: .clear, location: 0.2), .init(color: .black, location: 0.64)], startPoint: .bottomLeading, endPoint: .topTrailing)
            }
    }

    /// Le programme travaille surtout les jambes : la carte les montre plus bas (`pc-corps--jambes`).
    static func surtout(jambes poids: [Carnet.PoidsGroupe], femme: Bool) -> Bool {
        Mannequin.cadrage(poids: poids.map { (groupe: $0.groupe, n: $0.n) }, haut: .torse, femme: femme).jambes
    }
}

/// Les deux planches superposées qui tournent autour de l'axe vertical (`corpsPivotHTML`) : la silhouette s'affine de profil,
/// le côté qui s'éloigne s'assombrit, l'ombre au sol reste.
struct PivotRendu: View, Animatable {
    var angle: Double
    let femme: Bool
    let couleurs: [String: UIColor]

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        let r = angle * .pi / 180, c = cos(r), s = sin(r)
        let k = 0.4 + 0.6 * abs(c)
        let face = min(1, max(0, (c + 0.07) / 0.14))
        let a = 0.58, g = max(0, s) * a, d = max(0, -s) * a
        ZStack(alignment: .bottom) {
            Ellipse()
                .fill(RadialGradient(colors: [Color.black.opacity(0.3), .clear], center: .center, startRadius: 0, endRadius: 60))
                .frame(height: 14)
                .padding(.horizontal, 46)
                .scaleEffect(x: 0.75 + 0.25 * abs(c), y: 1)
            ZStack {
                vue(.face, ombreGauche: g, ombreDroite: d)
                    .opacity(face)
                vue(.dos, ombreGauche: d, ombreDroite: g)
                    .opacity(1 - face)
            }
            .scaleEffect(x: k, y: 1)
            .padding(.bottom, 10)
        }
    }

    private func vue(_ vue: Mannequin.Vue, ombreGauche: Double, ombreDroite: Double) -> some View {
        let figure = FigureMannequin(femme: femme, vue: vue, couleurs: couleurs)
        return figure
            .overlay {
                // L'ombre du côté qui s'éloigne, découpée sur le corps lui-même.
                LinearGradient(stops: [.init(color: Color.black.opacity(ombreGauche), location: 0.18), .init(color: Color.black.opacity(0), location: 0.5),
                                       .init(color: Color.black.opacity(ombreDroite), location: 0.82)], startPoint: .leading, endPoint: .trailing)
                    .mask { figure }
                    .allowsHitTesting(false)
            }
    }
}

/// Le corps qui pivote : glisser au doigt le fait tourner (il garde son élan, puis se cale sur la face ou le dos), toucher fait
/// un demi-tour. `angle` : 0 de face, 180 de dos.
struct CorpsPivot: View {
    let femme: Bool
    let couleurs: [String: UIColor]
    @Binding var angle: Double
    @State private var depart: Double?

    private var deFace: Bool { cos(angle * .pi / 180) >= 0 }

    var body: some View {
        PivotRendu(angle: angle, femme: femme, couleurs: couleurs)
            .contentShape(Rectangle())
            // De côté, il tourne ; de haut en bas, c'est la page qui défile, même le doigt sur le corps.
            .glisserDeCote { _, glisse in
                if depart == nil { depart = angle - glisse * 0.9 }
                angle = (depart ?? 0) + glisse * 0.9
            } fin: { v in
                depart = nil
                // L'élan au lâcher, en degrés par image, comme l'appli web.
                let vitesse = max(-12, min(12, v * 0.0144))
                withAnimation(.spring(response: 0.55, dampingFraction: 0.78)) { angle = ((angle + vitesse * 9) / 180).rounded() * 180 }
            }
            .onTapGesture { withAnimation(.spring(response: 0.55, dampingFraction: 0.78)) { angle = (angle / 180).rounded() * 180 + 180 } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Corps vu \(deFace ? "de face" : "de dos") : touche pour voir \(deFace ? "le dos" : "l'avant")")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { withAnimation { angle = (angle / 180).rounded() * 180 + 180 } }
    }
}

/// Le corps d'une séance passée, de face et de dos côte à côte (`corpsSVG`), muscles colorés selon leurs séries.
struct CorpsFaceEtDos: View {
    let poids: [Carnet.PoidsGroupe]
    let femme: Bool
    var couleurs: [String: UIColor]?
    @Environment(\.colorScheme) private var schema

    var body: some View {
        let sombre = schema == .dark
        let c = couleurs ?? CouleursCorps.seance(poids, sombre: sombre)
        VStack(spacing: 4) {
            HStack(spacing: 2) {
                FigureMannequin(femme: femme, vue: .face, couleurs: c)
                FigureMannequin(femme: femme, vue: .dos, couleurs: c)
            }
            HStack {
                Text("FACE").frame(maxWidth: .infinity)
                Text("DOS").frame(maxWidth: .infinity)
            }
            .font(.system(size: 11, weight: .bold))
            .tracking(1)
            .foregroundStyle(Theme.gris)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Muscles travaillés pendant cette séance")
    }
}
