import SwiftUI
import UIKit
import AskesisCoeur

extension Dessin.Teinte {
    var couleur: Color {
        switch self {
        case .encre: return Theme.encre
        case .gris: return Theme.gris
        case .olive: return Theme.olive
        case .oliveTexte: return Theme.oliveTexte
        case .corail: return Theme.corail
        case .sable: return Theme.sable
        case .ideal: return Theme.ideal
        case .piste: return Theme.creuxSurFond
        case .fond: return Theme.fond
        }
    }
}

/// La police des dessins : celle de l'app, arrondie.
enum TexteDessin {
    private static func police(_ taille: Double, _ noir: Bool) -> UIFont {
        let base = UIFont.systemFont(ofSize: CGFloat(taille), weight: noir ? .heavy : .bold)
        guard let arrondie = base.fontDescriptor.withDesign(.rounded) else { return base }
        return UIFont(descriptor: arrondie, size: CGFloat(taille))
    }

    /// La largeur d'un texte : le cœur place le reste d'après elle.
    static func mesure(_ texte: String, _ taille: Double, _ noir: Bool) -> Double {
        Double((texte as NSString).size(withAttributes: [.font: police(taille, noir)]).width)
    }
}

/// Peint un dessin calculé par le cœur sur toute la largeur qu'on lui donne, avec la police et les couleurs de l'app.
struct DessinVue: View {
    let dessin: Dessin
    /// Ce qui peut dépasser de chaque côté, dans la marge de la page.
    var debord: CGFloat = 0

    var body: some View {
        Canvas { contexte, place in
            var c = contexte
            let k = (place.width - 2 * debord) / CGFloat(dessin.largeur)
            c.translateBy(x: debord, y: 0)
            c.scaleBy(x: k, y: k)
            c.translateBy(x: 0, y: CGFloat(-dessin.haut))
            for t in dessin.traces { peindre(t, c) }
            for t in dessin.textes { ecrire(t, c) }
        }
        .padding(.horizontal, -debord)
        .aspectRatio(CGFloat(dessin.largeur / dessin.hauteur), contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func peindre(_ t: Dessin.Trace, _ c: GraphicsContext) {
        let encre = GraphicsContext.Shading.color(t.teinte.couleur.opacity(t.opacite))
        func point(_ p: Dessin.Point) -> CGPoint { CGPoint(x: p.x, y: p.y) }
        func ligne(_ a: Dessin.Point, _ b: Dessin.Point) -> Path { Path { $0.move(to: point(a)); $0.addLine(to: point(b)) } }
        switch t.forme {
        case .plein(let points):
            c.fill(Path { $0.addLines(points.map(point)); $0.closeSubpath() }, with: encre)
        case .rond(let centre, let rayon):
            c.fill(Path(ellipseIn: CGRect(x: centre.x - rayon, y: centre.y - rayon, width: 2 * rayon, height: 2 * rayon)), with: encre)
        case .barre(let x, let y, let largeur, let hauteur, let rayon):
            c.fill(Path(roundedRect: CGRect(x: x, y: y, width: largeur, height: hauteur), cornerRadius: min(rayon, largeur / 2, hauteur / 2), style: .continuous), with: encre)
        case .ligne(let a, let b, let epaisseur):
            c.stroke(ligne(a, b), with: encre, style: StrokeStyle(lineWidth: CGFloat(epaisseur), lineCap: .round))
        case .pointilles(let a, let b, let epaisseur, let ecart):
            c.stroke(ligne(a, b), with: encre, style: StrokeStyle(lineWidth: CGFloat(epaisseur), lineCap: .round, dash: [0.01, CGFloat(ecart)]))
        }
    }

    private func ecrire(_ t: Dessin.Texte, _ c: GraphicsContext) {
        func texte(_ couleur: Color) -> GraphicsContext.ResolvedText {
            c.resolve(Text(t.texte).font(.system(size: CGFloat(t.taille), weight: t.noir ? .heavy : .bold, design: .rounded)).foregroundStyle(couleur))
        }
        let place = CGSize(width: 1000, height: 200), vrai = texte(t.teinte.couleur), largeur = vrai.measure(in: place).width
        let gauche = t.ancre == .debut ? 0 : t.ancre == .fin ? largeur : largeur / 2
        // Le cœur donne la ligne d'écriture ; l'app, elle, pose le haut du texte.
        let origine = CGPoint(x: CGFloat(t.x) - gauche, y: CGFloat(t.y) - vrai.firstBaseline(in: place))
        if t.detoure {
            let fond = texte(Theme.fond)
            for i in 0..<12 {
                let angle = CGFloat(i) / 12 * 2 * .pi
                c.draw(fond, at: CGPoint(x: origine.x + cos(angle) * 2.6, y: origine.y + sin(angle) * 2.6), anchor: .topLeading)
            }
        }
        c.draw(vrai, at: origine, anchor: .topLeading)
    }
}

/// Un dessin qu'on touche : le doigt choisit un bâton ou une pesée, dont le détail s'écrit et reste ; touché encore, il s'efface. VoiceOver
/// passe de l'un à l'autre en balayant vers le haut ou le bas.
struct DessinTouchable<Quoi: DessinQuiSeTouche>: View {
    let quoi: Quoi
    /// Ce que c'est, pour VoiceOver.
    let lu: String
    /// Pour les captures : déjà touché.
    var depart: Int?
    @State private var touche: Int?

    var body: some View {
        let bulles = quoi.bulles, dessin = quoi.dessin(touche: touche, mesure: TexteDessin.mesure)
        DessinVue(dessin: dessin)
            .overlay {
                GeometryReader { g in
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { doigt in
                            guard !Doigt.aGlisse, g.size.width > 0 else { return }
                            let rang = quoi.rang(Double(doigt.x / g.size.width) * dessin.largeur)
                            touche = rang == touche ? nil : rang
                        }
                }
            }
            .sensoryFeedback(.selection, trigger: touche)
            .task { if let depart, touche == nil { touche = depart } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(lu)
            .accessibilityValue(touche.flatMap { bulles.indices.contains($0) ? bulles[$0] : nil } ?? "")
            .accessibilityAdjustableAction { sens in
                guard !bulles.isEmpty else { return }
                let ici = touche ?? bulles.count
                touche = sens == .increment ? min(bulles.count - 1, ici + 1) : max(0, ici - 1)
            }
    }
}

/// Le haut de Progrès : le chemin de crête à l'encre, Hector là où l'on en est, le drapeau au but.
struct CheminVue: View {
    /// Sa hauteur pour un point de large.
    static let rapport: CGFloat = 163 / 374
    let haut: Reperes.Haut

    private var humeur: Olive.Humeur {
        switch haut.cas {
        case .atteint: return .joyeuse
        case .saut, .tropBas, .eloigne, .contraire: return .concentree
        default: return .contente
        }
    }

    var body: some View {
        let chemin = CheminProgres(haut, mesure: TexteDessin.mesure)
        DessinVue(dessin: chemin.dessin, debord: 16)
            .overlay {
                GeometryReader { g in
                    let k = g.size.width / CGFloat(chemin.dessin.largeur), taille = CGFloat(CheminProgres.tete) * k
                    Olive(humeur: humeur, taille: taille)
                        .opacity(chemin.pale ? 0.45 : 1)
                        .position(x: CGFloat(chemin.hector.x) * k, y: CGFloat(chemin.hector.y - chemin.dessin.haut) * k - taille / 2)
                }
                .allowsHitTesting(false)
            }
    }
}

extension Text {
    /// Une phrase où ce qui est entre deux paires d'étoiles ressort : « **6 jours réussis** sur les 20 que tu as notés. »
    init(ressort phrase: String) {
        self = phrase.components(separatedBy: "**").enumerated().reduce(Text(verbatim: "")) { suite, morceau in
            let t = Text(verbatim: morceau.element)
            return suite + (morceau.offset % 2 == 1 ? t.fontWeight(.semibold).foregroundStyle(Theme.encre) : t.foregroundStyle(Theme.gris))
        }
    }
}

// MARK: Une ligne, sa jauge

extension Reperes.Sujet {
    var symbole: String {
        switch self {
        case .poids: return "scalemass.fill"
        case .repas: return "fork.knife"
        case .force: return "dumbbell.fill"
        case .cardio: return "heart.fill"
        case .proteines: return "fish.fill"
        case .eau: return "drop.fill"
        case .pas: return "shoeprints.fill"
        }
    }
}

extension Reperes.Etat {
    var couleur: Color {
        switch self {
        case .bien: return Theme.oliveTexte
        case .presque: return Theme.attention
        case .loin: return Theme.alerte
        case .neutre: return Theme.gris
        }
    }
}

/// Le trait entre deux lignes d'une page posée sur le fond.
struct TraitFin: View {
    var body: some View { Theme.creuxSurFond.frame(height: 1.5) }
}

/// Un sujet : son mot, sa phrase, et la personne sur la jauge face à l'idéal. Toucher la ligne ouvre son détail.
struct LigneRepere: View {
    /// Sa hauteur, sans air en plus.
    static let hauteur: CGFloat = 85
    let ligne: Reperes.Ligne
    /// La première n'a pas de trait au-dessus d'elle.
    var premiere = false
    /// Un peu plus (ou un peu moins) de place en haut et en bas.
    var air: CGFloat = 0
    let ouvrir: () -> Void

    var body: some View {
        Button(action: ouvrir) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 7) {
                    Image(systemName: ligne.sujet.symbole)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.encre)
                        .frame(width: 21)
                    Text(ligne.sujet.nom).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Theme.gris)
                    Spacer(minLength: 8)
                    HStack(spacing: 4) {
                        if ligne.etat == .bien { Image(systemName: "checkmark").font(.system(size: 11, weight: .black)) }
                        Text(ligne.mot).font(.system(size: 13.5, weight: .heavy, design: .rounded))
                    }
                    .foregroundStyle(ligne.etat.couleur)
                    Chevron()
                }
                .frame(height: 19)
                Text(ligne.phrase)
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.encre)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(height: 22)
                    .padding(.top, 3)
                    .padding(.bottom, 9)
                JaugeRepere(ligne: ligne)
            }
            .padding(.top, 9 + air)
            .padding(.bottom, 13 + air)
            .overlay(alignment: .top) { if !premiere { TraitFin() } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.pose)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(ligne.sujet.nom), \(ligne.mot) : \(ligne.phrase)")
        .accessibilityHint("Ouvre le détail")
        .accessibilityAddTraits(.isButton)
    }
}

struct Chevron: View {
    var body: some View {
        Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.gris.opacity(0.65))
    }
}

/// La jauge d'une ligne : la bande de l'idéal, et le rond de la personne dans la couleur de son mot. Sans avis, pas de rond.
private struct JaugeRepere: View {
    let ligne: Reperes.Ligne

    var body: some View {
        GeometryReader { g in
            let l = g.size.width, bas = CGFloat(ligne.ideal.lowerBound) * l, haut = CGFloat(ligne.ideal.upperBound) * l
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.creuxSurFond)
                Capsule().fill(Theme.ideal).frame(width: haut - bas).offset(x: bas)
            }
            // Le rond dépasse la jauge sans l'épaissir.
            .overlay(alignment: .leading) {
                if let place = ligne.place {
                    Circle()
                        .fill(ligne.etat.couleur)
                        .background(Circle().fill(Theme.fond).padding(-3))
                        .frame(width: 18, height: 18)
                        .offset(x: CGFloat(place) * l - 9)
                }
            }
        }
        .frame(height: 10)
        .animation(.snappy, value: ligne.place)
    }
}

/// Une ligne qui ouvre une suite, posée sur le fond : son symbole, son nom, où on en est.
struct LienDetail: View {
    let symbole: String
    let titre: String
    var valeur = ""
    let ouvrir: () -> Void

    var body: some View {
        Button(action: ouvrir) {
            HStack(spacing: 10) {
                Image(systemName: symbole).font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.encre).frame(width: 24)
                Text(titre).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.encre).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 8)
                if !valeur.isEmpty { Text(valeur).font(.system(size: 14, weight: .medium)).monospacedDigit().foregroundStyle(Theme.gris).lineLimit(1) }
                Chevron()
            }
            .frame(minHeight: 46)
            .overlay(alignment: .top) { TraitFin() }
            .contentShape(Rectangle())
        }
        .buttonStyle(.pose)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(valeur.isEmpty ? titre : "\(titre), \(valeur)")
        .accessibilityAddTraits(.isButton)
    }
}
