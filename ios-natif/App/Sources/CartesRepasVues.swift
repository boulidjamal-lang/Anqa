import SwiftUI
import UIKit
import AskesisCoeur

/// Une tuile de l'écran Repas (Pas du jour, Poids) : son icône, sa valeur, une ligne, et un petit graphique (`tuileStatsHTML`).
struct TuileStats: View {
    enum Sorte { case pas, poids }

    let sorte: Sorte
    let tuile: Calculs.TuileRepas
    let ouvrir: () -> Void
    @Environment(\.colorScheme) private var schema

    private var symbole: String { sorte == .pas ? "figure.walk" : "scalemass" }
    private var teinte: Color { sorte == .pas ? Color(uiColor: UIColor(hexa: 0x34D399)) : Color(uiColor: UIColor(hexa: 0x38BDF8)) }

    var body: some View {
        Button(action: ouvrir) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 9) {
                    Image(systemName: symbole)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(teinte)
                        .frame(width: 28, height: 28)
                        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    Text(tuile.titre)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(tuile.valeur)
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    if !tuile.unite.isEmpty {
                        Text(tuile.unite).font(.system(size: 14, weight: .bold)).foregroundStyle(.secondary)
                    }
                }
                if sorte == .poids && !tuile.vide {
                    Text(tuile.ligne)
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(Color.primary.opacity(0.08), in: Capsule())
                } else {
                    Text(tuile.ligne).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                graphique
                    .frame(height: 32)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: RouletteCartesRepas.hauteurCarte, alignment: .topLeading)
            .background(Theme.carte, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(tuile.titre) : \(tuile.valeur) \(tuile.unite). \(tuile.ligne)")
        .accessibilityHint(sorte == .pas ? "Note tes pas" : "Note ta pesée du jour")
    }

    @ViewBuilder
    private var graphique: some View {
        if sorte == .pas {
            BarresTuile(valeurs: tuile.serie.map { $0 ?? 0 }, repere: tuile.repere)
        } else {
            CourbeTuile(valeurs: tuile.serie, couleur: teinte)
        }
    }
}

/// Barres arrondies en dégradé, l'objectif en pointillés (`barresTuileSVG`).
struct BarresTuile: View {
    let valeurs: [Double]
    let repere: Double?

    var body: some View {
        Canvas { contexte, taille in
            guard !valeurs.isEmpty else { return }
            let maxi = max(1, valeurs.max() ?? 1, repere ?? 0) * 1.08
            let largeur = Double(taille.width) / Double(valeurs.count), hauteur = Double(taille.height)
            func y(_ v: Double) -> Double { hauteur - v / maxi * (hauteur - 4) }
            if let repere {
                var ligne = Path()
                ligne.move(to: CGPoint(x: 0, y: y(repere))); ligne.addLine(to: CGPoint(x: Double(taille.width), y: y(repere)))
                contexte.stroke(ligne, with: .color(Color.primary.opacity(0.35)), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
            }
            for (i, v) in valeurs.enumerated() where v > 0 {
                let h = max(3, hauteur - y(v))
                let rect = CGRect(x: Double(i) * largeur + largeur * 0.18, y: hauteur - h, width: largeur * 0.64, height: h)
                contexte.fill(Path(roundedRect: rect, cornerRadius: 3),
                              with: .linearGradient(Gradient(colors: [Color(uiColor: UIColor(hexa: 0x34D399)), Color(uiColor: UIColor(hexa: 0x22D3EE))]), startPoint: CGPoint(x: 0, y: rect.minY), endPoint: CGPoint(x: Double(taille.width), y: rect.maxY)))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Courbe lissée (Bézier) avec aire en dégradé et point final (`courbeTuileSVG`).
struct CourbeTuile: View {
    let valeurs: [Double?]
    let couleur: Color

    var body: some View {
        Canvas { contexte, taille in
            let connues = valeurs.enumerated().compactMap { i, v in v.map { (i, $0) } }
            guard connues.count >= 2, valeurs.count > 1 else { return }
            var mini = connues.map { $0.1 }.min() ?? 0, maxi = connues.map { $0.1 }.max() ?? 1
            if maxi - mini < 0.4 { let m = (maxi + mini) / 2; mini = m - 0.2; maxi = m + 0.2 }
            let n = Double(valeurs.count - 1), largeur = Double(taille.width), hauteur = Double(taille.height)
            let points = connues.map { CGPoint(x: Double($0.0) / n * largeur, y: 6 + (1 - ($0.1 - mini) / (maxi - mini)) * (hauteur - 12)) }
            var ligne = Path()
            ligne.move(to: points[0])
            for k in 1..<points.count {
                let a = points[k - 1], b = points[k], cx = (a.x + b.x) / 2
                ligne.addCurve(to: b, control1: CGPoint(x: cx, y: a.y), control2: CGPoint(x: cx, y: b.y))
            }
            var aire = ligne
            aire.addLine(to: CGPoint(x: points[points.count - 1].x, y: hauteur)); aire.addLine(to: CGPoint(x: points[0].x, y: hauteur)); aire.closeSubpath()
            contexte.fill(aire, with: .linearGradient(Gradient(colors: [couleur.opacity(0.35), couleur.opacity(0)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: hauteur)))
            contexte.stroke(ligne, with: .color(couleur), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
            if let dernier = points.last {
                let c = CGPoint(x: min(largeur - 3, Double(dernier.x)), y: dernier.y)
                let pastille = Path(ellipseIn: CGRect(x: c.x - 3.4, y: c.y - 3.4, width: 6.8, height: 6.8))
                contexte.fill(pastille, with: .color(couleur))
                contexte.stroke(pastille, with: .color(Color(uiColor: .secondarySystemGroupedBackground)), lineWidth: 1.5)
            }
        }
        .accessibilityHidden(true)
    }
}

/// L'hydratation : une gourde qui se remplit (vague animée), la quantité et les boutons d'ajout (`#bloc-eau`).
struct CarteHydratation: View {
    let modele: ModeleRepas
    /// Ouvre la saisie d'une autre quantité.
    let autre: () -> Void
    @State private var moteur = MoteurGourde()
    @State private var capteurs = CapteursGourde()
    @State private var etiquette: String?
    @State private var touches = 0
    @Environment(\.scenePhase) private var phase

    private var litres: String { moteur.texteAffiche ?? modele.eau.litresBus }

    var body: some View {
        // La gourde, le titre et la quantité ; dessous, les cinq boutons sur une seule ligne, sur toute la largeur (`#bloc-eau`).
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 16) {
                VueGourde(moteur: moteur)
                    .frame(width: 54)
                    // La toile garde de la place au-dessus du bouchon pour le filet d'eau : elle mord sur la marge.
                    .padding(.top, -10)
                VStack(alignment: .leading, spacing: 2) {
                    // Le titre, et à sa droite ce qu'on vient de verser (« +250 ml »).
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("Hydratation").font(.system(size: 17, weight: .semibold)).foregroundStyle(.secondary)
                        Spacer(minLength: 4)
                        Text(etiquette ?? " ")
                            .font(.system(size: 13, weight: .heavy))
                            .foregroundStyle(Theme.eau)
                            .opacity(etiquette == nil ? 0 : 1)
                            .animation(.easeOut(duration: 0.3), value: etiquette)
                            .accessibilityHidden(true)
                    }
                    (Text(litres).font(.system(size: 34, weight: .heavy, design: .rounded)).foregroundStyle(Color.primary)
                        + Text(" / \(modele.eau.litresBesoin)\u{a0}L").font(.system(size: 17, weight: .bold)).foregroundStyle(.secondary))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .accessibilityLabel("Eau bue : \(modele.eau.texte)\(modele.eau.atteint ? ", besoin du jour couvert" : "")")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            // Les trois quantités se partagent la largeur (la carte de la roulette ne fait que 82 % de la ligne : « +250 ml »
            // était coupé en « +25… »).
            HStack(spacing: 6) {
                bouton("+250 ml") { ajouter(250) }
                bouton("+500 ml") { ajouter(500) }
                bouton("+1 L") { ajouter(1000) }
                boutonIcone("ellipsis", "Autre quantité d'eau", action: autre)
                boutonIcone("minus", "Retirer 250 ml") { retirer() }
                    .disabled(modele.eau.bu <= 0)
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: RouletteCartesRepas.hauteurCarte, alignment: .leading)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
        .sensoryFeedback(.impact(weight: .light), trigger: touches)
        .onAppear {
            moteur.atteint = modele.eau.atteint
            moteur.niveau(MoteurGourde.partGourde(modele.eau.bu, modele.eau.besoin), immediat: true)
            capteurs.demarrer(moteur)
        }
        .onDisappear { capteurs.arreter() }
        .onChange(of: phase) { _, nouvelle in
            if nouvelle == .active { capteurs.demarrer(moteur) } else { capteurs.arreter() }
        }
        // Un autre jour, une saisie ailleurs : le niveau suit (hors versement, qui s'en charge lui-même).
        .onChange(of: modele.eau) { _, eau in
            if moteur.anim == nil {
                moteur.atteint = eau.atteint
                moteur.niveau(MoteurGourde.partGourde(eau.bu, eau.besoin), immediat: false)
            }
        }
        .onChange(of: modele.jour) { _, _ in
            moteur.arreter()
            moteur.atteint = modele.eau.atteint
            moteur.niveau(MoteurGourde.partGourde(modele.eau.bu, modele.eau.besoin), immediat: true)
        }
    }

    private func texteQuantite(_ ml: Double) -> String {
        let v = abs(ml)
        return (ml < 0 ? "−" : "+") + (v >= 1000 && v.truncatingRemainder(dividingBy: 1000) == 0 ? "\(Int(v / 1000)) L" : "\(Int(v)) ml")
    }

    private func ajouter(_ ml: Double) {
        let avant = modele.eau.bu
        withAnimation { modele.ajouterEau(ml) }
        versement(avant: avant)
    }

    private func retirer() {
        let avant = modele.eau.bu
        withAnimation { modele.retirerEau() }
        versement(avant: avant)
    }

    private func versement(avant: Double) {
        touches += 1
        let apres = modele.eau.bu
        guard apres != avant else { return }
        etiquette = texteQuantite(apres - avant)
        moteur.verser(avantMl: avant, apresMl: apres, quota: modele.eau.besoin, now: Date.timeIntervalSinceReferenceDate * 1000)
        Task {
            try? await Task.sleep(for: .milliseconds(1800))
            etiquette = nil
        }
    }

    private func bouton(_ titre: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(titre)
                .font(.system(size: 13, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, minHeight: 34)
                .background(Color.primary.opacity(0.07), in: Capsule())
                .foregroundStyle(Theme.eau)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ajouter \(String(titre.dropFirst()))")
    }

    private func boutonIcone(_ symbole: String, _ libelle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbole)
                .font(.system(size: 14, weight: .bold))
                .frame(width: 36, height: 34)
                .background(Color.primary.opacity(0.07), in: Capsule())
                .foregroundStyle(Theme.eau)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(libelle)
    }
}

/// Pas, Hydratation et Poids en roulette, comme les jours de la semaine : le défilement se cale au centre, et chaque carte s'incline,
/// rapetisse et s'estompe selon sa distance au centre (`renderCartesStatsRepas`). Toucher la carte du centre ouvre la saisie des pas ou de
/// la pesée ; les boutons de l'eau agissent même de côté.
struct RouletteCartesRepas: View {
    let modele: ModeleRepas
    let saisir: (SaisieRapide.Mode) -> Void
    @State private var centre: String? = "eau"
    /// La hauteur des trois cartes (210 avant : la partie hydratation prenait trop de place).
    static let hauteurCarte: CGFloat = 160

    var body: some View {
        GeometryReader { g in
            let largeur = g.size.width * 0.82
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    TuileStats(sorte: .pas, tuile: modele.tuilePas) { saisir(.pas) }
                        .frame(width: largeur)
                        .id("pas")
                        .effetRoulette()
                    CarteHydratation(modele: modele) { saisir(.eau) }
                        .frame(width: largeur)
                        .id("eau")
                        .effetRoulette()
                    TuileStats(sorte: .poids, tuile: modele.tuilePoids) { saisir(.poids) }
                        .frame(width: largeur)
                        .id("poids")
                        .effetRoulette()
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, (g.size.width - largeur) / 2, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $centre)
        }
        .frame(height: Self.hauteurCarte + 12)
    }
}

extension View {
    /// La carte s'incline, rapetisse et s'estompe quand elle s'éloigne du centre.
    func effetRoulette() -> some View {
        scrollTransition(.interactive, axis: .horizontal) { contenu, phase in
            let d = abs(phase.value)
            return contenu
                .rotation3DEffect(.degrees(-phase.value * 22), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                .scaleEffect(1 - d * 0.1)
                .opacity(1 - d * 0.45)
        }
    }
}
