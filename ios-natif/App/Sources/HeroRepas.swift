import SwiftUI
import UIKit
import AskesisCoeur

/// Les dégradés des anneaux et des jours de la semaine (ceux de l'appli web : `grad-kcal`, `grad-p`…).
enum DegradesRepas {
    private static func couleur(_ hex: UInt32) -> Color { Color(uiColor: UIColor(hexa: hex)) }

    static func de(_ a: UInt32, _ b: UInt32) -> LinearGradient {
        LinearGradient(colors: [couleur(a), couleur(b)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Les jours dans la cible : le vert menthe d'Olive.
    static let kcal = de(0x5FD99A, 0x2FA36B)
    static let kcalTrop = de(0xFB923C, 0xEF4444)
    /// Les jours au-delà de leur objectif, dans la roulette : rouge.
    static let kcalDepasse = de(0xFF6B6B, 0xDC2626)
    /// Les pastels d'Olive : corail, beurre, lavande.
    static let proteines = de(0xFFB4A0, 0xFF7A59)
    static let glucides = de(0xFFE08A, 0xF4B63F)
    static let lipides = de(0xC9BAFF, 0x8D6CF5)
    static let eau = LinearGradient(colors: [couleur(0x7DD3FC), couleur(0x0284C7)], startPoint: .top, endPoint: .bottom)
}

/// Les quatre anneaux du jour, l'un dans l'autre : les calories dehors, puis les protéines, les glucides et les lipides ; chacun se
/// remplit avec ce qui a été mangé, face à son objectif. Au-delà de l'objectif de calories, l'anneau passe à l'orange-rouge.
struct AnneauxConcentriques: View {
    let kcal: Double
    let proteines: Double
    let glucides: Double
    let lipides: Double
    let depasse: Bool
    /// Les calories mangées, au centre.
    let centre: String

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height) / 158
            ZStack {
                anneau(rayon: 72, epaisseur: 12, part: kcal, degrade: depasse ? DegradesRepas.kcalTrop : DegradesRepas.kcal, echelle: s)
                anneau(rayon: 58, epaisseur: 8, part: proteines, degrade: DegradesRepas.proteines, echelle: s)
                anneau(rayon: 47, epaisseur: 8, part: glucides, degrade: DegradesRepas.glucides, echelle: s)
                anneau(rayon: 36, epaisseur: 8, part: lipides, degrade: DegradesRepas.lipides, echelle: s)
                VStack(spacing: 1) {
                    Text(centre)
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundStyle(Theme.encre)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        // À quatre chiffres, le nombre rétrécit pour tenir dans l'anneau du milieu au lieu de passer dessus.
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: 56 * s)
                    Text("kcal").font(.system(size: 11, weight: .heavy)).foregroundStyle(.secondary)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .accessibilityHidden(true)
    }

    private func anneau(rayon: Double, epaisseur: Double, part: Double, degrade: LinearGradient, echelle: Double) -> some View {
        ZStack {
            Circle().stroke(Theme.creux, lineWidth: epaisseur * echelle)
            Circle()
                .trim(from: 0, to: max(0.0001, min(1, part)))
                .stroke(degrade, style: StrokeStyle(lineWidth: epaisseur * echelle, lineCap: .round))
                .opacity(part > 0 ? 1 : 0)
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 1.1), value: part)
        }
        .frame(width: rayon * 2 * echelle, height: rayon * 2 * echelle)
    }
}

/// Le résumé du jour : les anneaux, ce qu'il reste à manger (« Il te reste 2 140 / 2 140 kcal »), les protéines, glucides et lipides.
/// Toucher une macro ouvre sa courbe dans Progrès ; le reste de la carte, d'où vient l'objectif (`.summary-card`).
struct ResumeRepas: View {
    let modele: ModeleRepas
    /// Ouvre « Ta journée » : d'où vient l'objectif.
    let detail: () -> Void
    /// Ouvre la courbe d'une macro dans Progrès.
    let macro: () -> Void
    /// Ouvre le profil (âge et taille manquants).
    let profil: () -> Void

    private func part(_ mange: Double, _ objectif: Double) -> Double { objectif > 0 ? min(1, max(0, mange / objectif)) : 0 }
    private func fr(_ x: Double) -> String { ModeleRepas.nombre(x).replacingOccurrences(of: "\u{a0}", with: "\u{202f}") }

    var body: some View {
        // Les anneaux et « Il te reste », dans une carte d'Olive : les anneaux aux couleurs des pastels (menthe, corail, beurre,
        // lavande), les chiffres en police arrondie.
        HStack(alignment: .center, spacing: 14) {
            AnneauxConcentriques(kcal: part(modele.totaux.kcal, modele.cibles.cible), proteines: part(modele.totaux.proteines, modele.cibles.proteines),
                                 glucides: part(modele.totaux.glucides, modele.cibles.glucides), lipides: part(modele.totaux.lipides, modele.cibles.lipides),
                                 depasse: modele.totaux.kcal > modele.cibles.cible * 1.02, centre: ModeleRepas.nombre(modele.totaux.kcal))
                .frame(width: 136, height: 136)
            VStack(alignment: .leading, spacing: 0) {
                Text(modele.reste >= 0 ? "Il te reste" : "Dépassement")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .tracking(0.9)
                    .foregroundStyle(Theme.gris)
                    .textCase(.uppercase)
                (Text(fr(abs(modele.reste)))
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .foregroundStyle(modele.reste >= 0 ? Theme.encre : Theme.alerte)
                    + Text("/\(fr(modele.cibles.cible))\u{a0}kcal")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.gris))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .padding(.top, 2)
                if let prevue = modele.seancePrevueHeros {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Image(systemName: "dumbbell.fill").font(.system(size: 11)).foregroundStyle(Theme.accent)
                        (Text("dont ") + Text(prevue.kcal).fontWeight(.heavy).foregroundStyle(Theme.encre) + Text(" · séance \(prevue.moment)"))
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.gris)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 5)
                }
                if let semaine = modele.semaineHeros {
                    Text(semaine)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.gris)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 5)
                }
                if modele.cibles.estime {
                    Button(action: profil) {
                        Text("Objectif estimé : renseigne ton âge et ta taille")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.accent)
                            .multilineTextAlignment(.leading)
                            .underline(true, pattern: .dot)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 5)
                }
                VStack(spacing: 0) {
                    ligneMacro("Protéines", modele.totaux.proteines, modele.cibles.proteines, Pastel.peche.fort)
                    ligneMacro("Glucides", modele.totaux.glucides, modele.cibles.glucides, Pastel.beurre.fort)
                    ligneMacro("Lipides", modele.totaux.lipides, modele.cibles.lipides, Pastel.lavande.fort)
                }
                .padding(.top, 8)
                if let detailNutri = modele.detailNutri {
                    nutri(detailNutri).padding(.top, 8)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(18)
        .carteOlive(26)
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .onTapGesture(perform: detail)
        .accessibilityElement(children: .contain)
        .accessibilityHint("Montre d'où vient l'objectif du jour")
    }

    private func ligneMacro(_ nom: String, _ mange: Double, _ objectif: Double, _ couleur: Color) -> some View {
        Button(action: macro) {
            // Le nombre ne passe jamais à la ligne (« 29/157 » puis « g ») : c'est le nom qui rapetisse s'il le faut.
            HStack(spacing: 6) {
                Circle().fill(couleur).frame(width: 10, height: 10)
                Text(nom)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 4)
                (Text(ModeleRepas.nombre(mange)).fontWeight(.black).foregroundStyle(Theme.encre) + Text("/\(ModeleRepas.nombre(objectif))\u{a0}g").foregroundStyle(Theme.gris))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .layoutPriority(1)
            }
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(nom) : \(ModeleRepas.nombre(mange)) grammes sur \(ModeleRepas.nombre(objectif))")
        .accessibilityHint("Voir la courbe et l'objectif")
    }

    private func nutri(_ detail: ModeleRepas.DetailNutri) -> some View {
        Flux(espace: 10) {
            ForEach(detail.lignes) { ligne in
                (Text(ligne.libelle + " ").foregroundStyle(.secondary)
                    + Text(ligne.valeur).fontWeight(.semibold).foregroundStyle(ligne.etat == "depasse" ? Theme.alerte : ligne.etat == "manque" ? Theme.glucides : Theme.encre))
                    .font(.system(size: 12))
                    .accessibilityLabel("\(ligne.libelle) : \(ligne.valeur), \(ligne.repere)")
            }
            Text(detail.source).font(.system(size: 11)).foregroundStyle(.secondary)
        }
    }
}

/// La semaine du jour affiché : un mini-anneau par jour (calories du jour face à l'objectif), en roulette — les jours défilent au-dessus
/// d'un trait lavande fixe au centre ; le jour au centre est le jour affiché, en grand, les voisins restent droits et s'estompent un
/// peu vers les bords (`renderSemaine`). Une journée réussie (90 % de l'objectif et plus, sans le dépasser) a son anneau rempli de menthe ; une journée
/// au-delà de son objectif a son anneau rouge. Chaque jour passé vibre un peu.
struct SemaineRepas: View {
    let modele: ModeleRepas
    @State private var centre: String?
    @State private var attente: Task<Void, Never>?
    @Environment(\.colorScheme) private var schema
    @Environment(Application.self) private var application

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text(ModeleRepas.moisEtAnnee(centre ?? modele.jour))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
                Spacer()
                if !modele.estAujourdHui {
                    Button {
                        withAnimation { centre = modele.aujourdHui }
                    } label: {
                        Text("Aujourd'hui")
                            .font(.system(size: 12, weight: .heavy))
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Theme.creux, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            // Un peu de marge : la première ligne d'une section de liste est coupée par l'arrondi de ses coins.
            .padding(.horizontal, 16)
            .padding(.top, 14)
            GeometryReader { g in
                let largeurJour = g.size.width / 7
                ZStack(alignment: .bottom) {
                    // Le trait fixe au centre : le jour au-dessus est le jour affiché.
                    Capsule()
                        .fill(Pastel.lavande.fort)
                        .frame(width: 18, height: 4)
                        .padding(.bottom, 2)
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 0) {
                            ForEach(modele.joursDeLaRoulette()) { j in
                                cellule(j, largeur: largeurJour)
                                    .id(j.jour)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .contentMargins(.horizontal, largeurJour * 3, for: .scrollContent)
                    .scrollTargetBehavior(.viewAligned)
                    .scrollPosition(id: $centre)
                    // Les bords s'estompent sans disparaître : les jours voisins restent lisibles.
                    .mask(LinearGradient(stops: [.init(color: .black.opacity(0.45), location: 0), .init(color: .black, location: 0.1), .init(color: .black, location: 0.9), .init(color: .black.opacity(0.45), location: 1)],
                                         startPoint: .leading, endPoint: .trailing))
                }
            }
            .frame(height: 88)
        }
        .sensoryFeedback(.selection, trigger: centre)
        .onAppear { if centre == nil { centre = modele.jour } }
        .onChange(of: modele.jour) { _, jour in
            if centre != jour { withAnimation { centre = jour } }
        }
        .onChange(of: centre) { _, nouveau in
            // Le défilement s'est arrêté : le jour sous la fenêtre devient le jour affiché ; un jour à venir ramène au jour affiché.
            attente?.cancel()
            attente = Task {
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled, let nouveau, nouveau != modele.jour else { return }
                if nouveau > modele.aujourdHui {
                    withAnimation { centre = modele.jour }
                } else {
                    withAnimation(.easeOut(duration: 0.22)) { modele.aller(nouveau) }
                }
            }
        }
    }

    private func cellule(_ j: ModeleRepas.JourRoulette, largeur: CGFloat) -> some View {
        let jour = j.jour, futur = j.futur, numero = j.numero
        let actif = jour == (centre ?? modele.jour)
        let part = futur ? 0 : modele.partDuJour(jour)
        let depasse = !futur && modele.depasseLeJour(jour)
        let reussi = part >= 0.9 && !depasse
        let taille: CGFloat = actif ? 46 : 34, epaisseur: CGFloat = actif ? 5 : 3.5
        let encre: Color = futur ? Theme.encre.opacity(0.78) : Theme.encre
        return Button {
            guard !futur else { return }
            withAnimation(.easeOut(duration: 0.25)) { centre = jour }
        } label: {
            VStack(spacing: 4) {
                Text(j.lettre)
                    .font(.system(size: actif ? 12.5 : 11.5, weight: actif ? .black : .bold))
                    .foregroundStyle(actif ? Theme.encre : Theme.encre.opacity(0.7))
                ZStack {
                    Circle().fill(reussi ? Pastel.menthe.fond : Color.clear)
                    Circle().stroke(Theme.encre.opacity(actif ? 0.12 : 0.22), lineWidth: epaisseur)
                    Circle()
                        .trim(from: 0, to: max(0.001, part))
                        .stroke(depasse ? DegradesRepas.kcalDepasse : DegradesRepas.kcal, style: StrokeStyle(lineWidth: epaisseur, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .opacity(part > 0 ? 1 : 0)
                    Text("\(numero)")
                        .font(.system(size: actif ? 20 : 15, weight: futur ? .semibold : .heavy, design: .rounded))
                        .foregroundStyle(encre)
                }
                .frame(width: taille, height: taille)
                .padding(2)
            }
            .animation(.snappy(duration: 0.25), value: actif)
            .padding(.top, 4)
            .padding(.bottom, 12)
            .frame(width: largeur)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(futur)
        .opacity(futur ? 0.85 : 1)
        .scrollTransition(.interactive, axis: .horizontal) { contenu, phase in
            // Les jours restent droits, à plat ; ils s'estompent juste un peu vers les bords (en jours : trois et demi d'un bord à l'autre).
            let a = min(3.2, abs(phase.value * 3.5))
            return contenu.opacity(1 - a * 0.06)
        }
        .accessibilityLabel("\(numero)\(depasse ? " : objectif dépassé" : part > 0 ? " : \(Int((part * 100).rounded())) % de l'objectif" : "")")
        .accessibilityAddTraits(actif ? .isSelected : [])
    }
}
