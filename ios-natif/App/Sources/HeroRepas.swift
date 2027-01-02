import SwiftUI
import UIKit
import AskesisCoeur

/// Les dégradés des anneaux et des jours de la semaine : l'olive pour les calories, les trois neutres pour les macros, le rouge
/// au-delà de l'objectif.
enum DegradesRepas {
    static func de(_ couleurs: [Color]) -> LinearGradient {
        LinearGradient(colors: couleurs, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Chaque nuance : (en clair, en sombre).
    private static func de(_ a: (UInt32, UInt32), _ b: (UInt32, UInt32)) -> LinearGradient {
        de([Theme.couleur(clair: a.0, sombre: a.1), Theme.couleur(clair: b.0, sombre: b.1)])
    }

    static let kcal = de(Degrade.olive)
    /// Les calories au-delà de leur objectif, sur l'anneau du jour comme dans la roulette.
    static let kcalDepasse = de((0xDE5B49, 0xFF9187), (0xB42318, 0xE05446))
    static let proteines = de((0x4A3F40, 0xFFFFFF), (0x211A1D, 0xEFE5D6))
    static let glucides = de((0x937C5B, 0xC2AE8F), (0x7A6344, 0xA8936F))
    static let lipides = de((0xCDB588, 0x8F806D), (0xB79B69, 0x7B6D5B))
}

/// Les quatre anneaux du jour, l'un dans l'autre : les calories dehors, puis les protéines, les glucides et les lipides ; chacun se
/// remplit avec ce qui a été mangé, face à son objectif. Au-delà de l'objectif de calories, l'anneau passe au rouge.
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
                anneau(rayon: 72, epaisseur: 12, part: kcal, degrade: depasse ? DegradesRepas.kcalDepasse : DegradesRepas.kcal, echelle: s)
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
                    Text("kcal").font(.system(size: 11, weight: .heavy)).foregroundStyle(Theme.gris)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .accessibilityHidden(true)
    }

    private func anneau(rayon: Double, epaisseur: Double, part: Double, degrade: LinearGradient, echelle: Double) -> some View {
        ZStack {
            Circle().stroke(Theme.creuxSurFond, lineWidth: epaisseur * echelle)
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

/// Le résumé du jour : les anneaux, ce qu'il reste à manger (« Il te reste 2 140 / 2 140 kcal »), les protéines, glucides et lipides ;
/// fibres, sucres et sel sur une ligne quand des aliments les portent (leurs repères sont dans « Ta journée »).
/// Toucher une macro ouvre sa courbe dans Progrès ; le reste, d'où vient l'objectif (`.summary-card`). Posé sur le fond, sans carte.
struct ResumeRepas: View {
    let modele: ModeleRepas
    /// Ouvre « Ta journée » : d'où vient l'objectif.
    let detail: () -> Void
    /// Ouvre la courbe d'une macro dans Progrès.
    let macro: () -> Void
    /// Ouvre le profil (âge et taille manquants).
    let profil: () -> Void

    private var titre: String {
        switch modele.etat {
        case .reste: return "Il te reste"
        case .atteint: return "Objectif atteint"
        case .depasse: return "Dépassement"
        }
    }

    private func part(_ mange: Double, _ objectif: Double) -> Double { objectif > 0 ? min(1, max(0, mange / objectif)) : 0 }
    private func fr(_ x: Double) -> String { ModeleRepas.nombre(x).replacingOccurrences(of: "\u{a0}", with: "\u{202f}") }

    var body: some View {
        // Les anneaux et « Il te reste » : l'olive pour les calories, trois neutres pour les macros, les chiffres en police arrondie.
        // Chaque ligne qui peut rétrécir a une hauteur fixe : la liste mesurait le bloc avec le texte à sa taille normale, le
        // dessinait avec le texte rétréci, et la page dépassait de la différence.
        VStack(spacing: 8) {
            HStack(alignment: .center, spacing: 18) {
                AnneauxConcentriques(kcal: part(modele.totaux.kcal, modele.cibles.cible), proteines: part(modele.totaux.proteines, modele.cibles.proteines),
                                     glucides: part(modele.totaux.glucides, modele.cibles.glucides), lipides: part(modele.totaux.lipides, modele.cibles.lipides),
                                     depasse: modele.etat == .depasse, centre: ModeleRepas.nombre(modele.totaux.kcal))
                    .frame(width: 134, height: 134)
                    .visite("anneaux")
                VStack(alignment: .leading, spacing: 0) {
                    Text(titre)
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .tracking(0.9)
                        .foregroundStyle(Theme.gris)
                        .textCase(.uppercase)
                    (Text((modele.etat == .atteint ? "+" : "") + fr(abs(modele.reste)))
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .foregroundStyle(modele.etat == .depasse ? Theme.alerte : Theme.encre)
                        + Text("/\(fr(modele.cibles.cible))\u{a0}kcal")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.gris))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(height: 36)
                        .padding(.top, 1)
                    if let prevue = modele.seancePrevueHeros {
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Image(systemName: "dumbbell.fill").font(.system(size: 11)).foregroundStyle(Theme.gris)
                            (Text("dont ") + Text(prevue.kcal).fontWeight(.heavy).foregroundStyle(Theme.encre) + Text(" · séance \(prevue.moment)"))
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(Theme.gris)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(height: 14)
                        .padding(.top, 4)
                    }
                    if let semaine = modele.semaineHeros {
                        Text(semaine)
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.gris)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(height: 14)
                            .padding(.top, 4)
                    }
                    if modele.cibles.estime {
                        Button(action: profil) {
                            Text("Objectif estimé : renseigne ton âge et ta taille")
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.accent)
                                .multilineTextAlignment(.leading)
                                .underline(true, pattern: .dot)
                        }
                        .buttonStyle(.pose)
                        .padding(.top, 5)
                    }
                    // Sur un petit iPhone, les trois lignes rapetissent ensemble, pas la plus longue toute seule.
                    ViewThatFits(in: .horizontal) {
                        lignesMacros(15)
                        lignesMacros(13.5)
                        lignesMacros(12)
                    }
                    .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .visite("reste")
            }
            if let detailNutri = modele.detailNutri { nutri(detailNutri) }
        }
        .contentShape(Rectangle())
        .auToucher(detail)
        .accessibilityElement(children: .contain)
        .accessibilityHint("Montre d'où vient l'objectif du jour")
    }

    private func lignesMacros(_ taille: CGFloat) -> some View {
        VStack(spacing: 0) {
            ligneMacro("Protéines", modele.totaux.proteines, modele.cibles.proteines, Theme.proteines, taille)
            ligneMacro("Glucides", modele.totaux.glucides, modele.cibles.glucides, Theme.glucides, taille)
            ligneMacro("Lipides", modele.totaux.lipides, modele.cibles.lipides, Theme.lipides, taille)
        }
    }

    private func ligneMacro(_ nom: String, _ mange: Double, _ objectif: Double, _ couleur: Color, _ taille: CGFloat) -> some View {
        Button(action: macro) {
            // Le nombre ne passe jamais à la ligne (« 29/157 » puis « g ») : c'est le nom qui rapetisse s'il le faut.
            HStack(spacing: 6) {
                Circle().fill(couleur).frame(width: 10, height: 10)
                Text(nom)
                    .font(.system(size: taille, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 2)
                (Text(ModeleRepas.nombre(mange)).fontWeight(.black).foregroundStyle(Theme.encre) + Text("/\(ModeleRepas.nombre(objectif))\u{a0}g").foregroundStyle(Theme.gris))
                    .font(.system(size: taille, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .layoutPriority(1)
            }
            .frame(height: 18)
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pose)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(nom) : \(ModeleRepas.nombre(mange)) grammes sur \(ModeleRepas.nombre(objectif))")
        .accessibilityHint("Voir la courbe et l'objectif")
    }

    private func nutri(_ detail: ModeleRepas.DetailNutri) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(detail.lignes.enumerated()), id: \.element.id) { rang, ligne in
                if rang > 0 { Spacer(minLength: 6) }
                (Text(ligne.libelle + " ").foregroundStyle(Theme.gris)
                    + Text(ligne.valeur).fontWeight(.semibold).foregroundStyle(ligne.etat == "depasse" ? Theme.alerte : ligne.etat == "manque" ? Theme.attention : Theme.encre))
                    .font(.system(size: 11.5))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityLabel("\(ligne.libelle) : \(ligne.valeur), \(ligne.repere)")
            }
        }
        .frame(height: 14)
    }
}

/// Le doigt prend la roulette (iOS 18 le dit) : la place qu'on allait lui redemander ne compte plus.
private struct PriseAuDoigt: ViewModifier {
    let prise: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollPhaseChange { _, phase in if phase == .interacting { prise() } }
        } else {
            content
        }
    }
}

/// La semaine du jour affiché : un mini-anneau par jour (calories du jour face à l'objectif), en roulette — les jours défilent au-dessus
/// d'un trait d'encre fixe au centre ; le jour au centre est le jour affiché, en grand, les voisins restent droits et s'estompent un
/// peu vers les bords (`renderSemaine`). Une journée réussie (90 % de l'objectif et plus, sans le dépasser) a son anneau rempli de blanc ; une journée
/// qui l'a dépassé (`Cibles.etat`) a son anneau rouge. Chaque jour passé vibre un peu. Le mois ne s'écrit pas : un autre jour qu'aujourd'hui a sa
/// date dans l'en-tête, avec le retour (`SalutDemarrage`).
struct SemaineRepas: View {
    static let hauteur: CGFloat = 80
    let modele: ModeleRepas
    @State private var centre: String?
    @State private var attente: Task<Void, Never>?
    /// L'appli a demandé un jour et la roulette n'y est pas encore posée : d'ici là, la place qu'elle annonce n'est pas un choix du doigt.
    @State private var enRoute = false
    @State private var pose: Task<Void, Never>?
    @Environment(\.colorScheme) private var schema
    @Environment(Application.self) private var application

    init(modele: ModeleRepas) {
        self.modele = modele
        // Le jour est connu avant la première mise en page.
        _centre = State(initialValue: modele.jour)
    }

    var body: some View {
        GeometryReader { g in
            let largeurJour = g.size.width / 7
            ZStack(alignment: .bottom) {
                // Le trait fixe au centre : le jour au-dessus est le jour affiché.
                Capsule()
                    .fill(Theme.encre)
                    .frame(width: 18, height: 4)
                // Pas avant d'avoir sa largeur : posée pendant que la page s'ouvre encore, la roulette restait à des jours de là.
                if largeurJour > 20 {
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
                    .modifier(PriseAuDoigt { pose?.cancel(); enRoute = false })
                    // Les bords s'estompent sans disparaître : les jours voisins restent lisibles.
                    .mask(LinearGradient(stops: [.init(color: .black.opacity(0.45), location: 0), .init(color: .black, location: 0.1), .init(color: .black, location: 0.9), .init(color: .black.opacity(0.45), location: 1)],
                                         startPoint: .leading, endPoint: .trailing))
                }
            }
            .onChange(of: largeurJour) { _, _ in sePoser(apres: .milliseconds(50)) }
        }
        .frame(height: Self.hauteur)
        .sensoryFeedback(trigger: centre) { avant, apres in avant == nil || apres == nil ? nil : .selection }
        // Ouverte depuis un autre onglet, la page se pose en même temps qu'elle arrive.
        .onAppear { sePoser(apres: .milliseconds(150)) }
        .onDisappear { pose?.cancel(); enRoute = false }
        .onChange(of: modele.jour) { _, jour in
            guard centre != jour else { return }
            // L'appli change de jour (« Vérifier », « Aujourd'hui », minuit) : la roulette y roule, puis s'y pose.
            enRoute = true
            withAnimation { centre = jour }
            sePoser(apres: .milliseconds(600))
        }
        .onChange(of: centre) { _, nouveau in
            // Le défilement s'est arrêté : le jour sous la fenêtre devient le jour affiché ; un jour à venir ramène au jour affiché.
            attente?.cancel()
            guard !enRoute else { return }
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

    /// Redemande à la roulette le jour affiché, sans animation, jusqu'à ce qu'elle y soit : demandée pendant que la page arrive ou pendant un
    /// autre trajet, sa place pouvait se perdre, et la page revenait au jour d'avant.
    private func sePoser(apres delai: Duration) {
        pose?.cancel()
        pose = Task {
            try? await Task.sleep(for: delai)
            var sansAnimation = Transaction()
            sansAnimation.disablesAnimations = true
            for _ in 0..<5 {
                guard !Task.isCancelled else { return }
                enRoute = true
                withTransaction(sansAnimation) { centre = nil }
                await Task.yield()
                withTransaction(sansAnimation) { centre = modele.jour }
                try? await Task.sleep(for: .milliseconds(120))
                if centre == modele.jour { break }
            }
            guard !Task.isCancelled else { return }
            enRoute = false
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
            VStack(spacing: 3) {
                Text(j.lettre)
                    .font(.system(size: actif ? 12.5 : 11.5, weight: actif ? .black : .bold))
                    .foregroundStyle(actif ? Theme.encre : Theme.encre.opacity(0.7))
                ZStack {
                    Circle().fill(reussi ? Theme.carte : Color.clear)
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
            .padding(.top, 2)
            .padding(.bottom, 10)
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
