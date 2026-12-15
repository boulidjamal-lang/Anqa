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
    static let proteines = de(0xFDA4AF, 0xF43F5E)
    static let glucides = de(0xFDE68A, 0xF59E0B)
    static let lipides = de(0xC4B5FD, 0x7C3AED)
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
                        .font(.system(size: 21, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("kcal").font(.system(size: 11, weight: .heavy)).foregroundStyle(.secondary)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .accessibilityHidden(true)
    }

    private func anneau(rayon: Double, epaisseur: Double, part: Double, degrade: LinearGradient, echelle: Double) -> some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.09), lineWidth: epaisseur * echelle)
            Circle()
                .trim(from: 0, to: max(0.0001, min(1, part)))
                .stroke(degrade, style: StrokeStyle(lineWidth: epaisseur * echelle, lineCap: .round))
                .opacity(part > 0 ? 1 : 0)
                .shadow(color: Color(red: 34 / 255, green: 211 / 255, blue: 238 / 255).opacity(0.35), radius: 4)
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
        // Le style Olive : deux tuiles pastel (les calories qui restent, les protéines à prendre), puis une carte blanche avec
        // les glucides, les lipides et les précisions du jour (séance prévue, semaine, objectif estimé, nutriments).
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                let resteP = modele.cibles.proteines - modele.totaux.proteines
                tuile(.peche, titre: "Calories", valeur: fr(abs(modele.reste)), suite: modele.reste >= 0 ? "à manger" : "de trop",
                      detailTexte: "\(fr(modele.totaux.kcal)) / \(fr(modele.cibles.cible)) kcal", part: part(modele.totaux.kcal, modele.cibles.cible),
                      alerte: modele.reste < 0, action: detail)
                    .accessibilityHint("Montre d'où vient l'objectif du jour")
                tuile(.lavande, titre: "Protéines", valeur: resteP > 0 ? "\(ModeleRepas.nombre(resteP))\u{a0}g" : "Fait", suite: resteP > 0 ? "à prendre" : "",
                      detailTexte: "\(ModeleRepas.nombre(modele.totaux.proteines)) / \(ModeleRepas.nombre(modele.cibles.proteines)) g",
                      part: part(modele.totaux.proteines, modele.cibles.proteines), alerte: false, action: macro)
                    .accessibilityHint("Voir la courbe et l'objectif")
            }
            VStack(alignment: .leading, spacing: 0) {
                ligneMacro("Glucides", modele.totaux.glucides, modele.cibles.glucides, Theme.glucides)
                ligneMacro("Lipides", modele.totaux.lipides, modele.cibles.lipides, Theme.lipides)
                if let prevue = modele.seancePrevueHeros {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Image(systemName: "dumbbell.fill").font(.system(size: 11)).foregroundStyle(Theme.accent)
                        (Text("dont ") + Text(prevue.kcal).fontWeight(.heavy).foregroundStyle(Color.primary) + Text(" · séance \(prevue.moment)"))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 6)
                }
                if let semaine = modele.semaineHeros {
                    Text(semaine)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)
                }
                if modele.cibles.estime {
                    Button(action: profil) {
                        Text("Objectif estimé : renseigne ton âge et ta taille")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(Theme.accent)
                            .multilineTextAlignment(.leading)
                            .underline(true, pattern: .dot)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 6)
                }
                if let detailNutri = modele.detailNutri {
                    nutri(detailNutri).padding(.top, 8)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .carteOlive(22)
        }
        .padding(.bottom, 4)
        .accessibilityElement(children: .contain)
    }

    /// Une tuile pastel : son titre, le chiffre en grand et ce qu'il veut dire, une barre de progression, le détail en petit.
    private func tuile(_ pastel: Pastel, titre: String, valeur: String, suite: String, detailTexte: String, part: Double, alerte: Bool,
                       action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Text(titre)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(pastel.texte)
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(valeur)
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundStyle(alerte ? Theme.alerte : Theme.encre)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(suite)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.encre.opacity(0.8))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.carte.opacity(0.85))
                        Capsule().fill(alerte ? Theme.alerte : pastel.fort)
                            .frame(width: max(part > 0 ? 10 : 0, g.size.width * part))
                            .animation(.spring(response: 0.7, dampingFraction: 0.85), value: part)
                    }
                }
                .frame(height: 10)
                Text(detailTexte)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(pastel.texte)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .tuilePastel(pastel, rayon: 24)
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(titre) : \(valeur) \(suite), \(detailTexte)")
    }

    private func ligneMacro(_ nom: String, _ mange: Double, _ objectif: Double, _ couleur: Color) -> some View {
        Button(action: macro) {
            // Le nombre ne passe jamais à la ligne (« 29/157 » puis « g ») : c'est le nom qui rapetisse s'il le faut.
            HStack(spacing: 6) {
                Circle().fill(couleur).frame(width: 9, height: 9).shadow(color: couleur, radius: 3)
                Text(nom)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 4)
                (Text(ModeleRepas.nombre(mange)).fontWeight(.heavy).foregroundStyle(Color.primary) + Text("/\(ModeleRepas.nombre(objectif))\u{a0}g").foregroundStyle(.secondary))
                    .font(.system(size: 15, weight: .semibold))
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
                    + Text(ligne.valeur).fontWeight(.semibold).foregroundStyle(ligne.etat == "depasse" ? Theme.alerte : ligne.etat == "manque" ? Theme.glucides : Color.primary))
                    .font(.system(size: 12))
                    .accessibilityLabel("\(ligne.libelle) : \(ligne.valeur), \(ligne.repere)")
            }
            Text(detail.source).font(.system(size: 11)).foregroundStyle(.secondary)
        }
    }
}

/// La semaine du jour affiché : un mini-anneau par jour (calories du jour face à l'objectif), en roulette — les jours défilent sous une
/// fenêtre fixe au centre, le jour au centre est le jour affiché, et les voisins s'inclinent comme sur une roue (`renderSemaine`).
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
                            .background(Color.primary.opacity(0.08), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                TemoinSynchro(synchro: application.synchro).font(.system(size: 15))
            }
            // Un peu de marge : la première ligne d'une section de liste est coupée par l'arrondi de ses coins.
            .padding(.horizontal, 16)
            .padding(.top, 14)
            GeometryReader { g in
                let largeurJour = g.size.width / 7
                ZStack {
                    // La fenêtre fixe au centre : le jour dessous est le jour affiché.
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Theme.encre)
                        .frame(width: largeurJour)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Pastel.lavande.fort).offset(y: 4).frame(width: largeurJour))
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
            .frame(height: 76)
        }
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
        let encre: Color = actif ? Color(uiColor: .systemBackground) : (futur ? Color.primary.opacity(0.78) : Color.primary)
        return Button {
            guard !futur else { return }
            withAnimation(.easeOut(duration: 0.25)) { centre = jour }
        } label: {
            VStack(spacing: 4) {
                Text(j.lettre)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(actif ? Color(uiColor: .systemBackground) : Color.primary.opacity(0.7))
                ZStack {
                    Circle().stroke(actif ? Color.gray.opacity(0.35) : Color.primary.opacity(0.22), lineWidth: 3.5)
                    Circle()
                        .trim(from: 0, to: max(0.001, part))
                        .stroke(DegradesRepas.kcal, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .opacity(part > 0 ? 1 : 0)
                    Text("\(numero)")
                        .font(.system(size: 15, weight: futur ? .semibold : .heavy, design: .rounded))
                        .foregroundStyle(encre)
                }
                .frame(width: 34, height: 34)
                .padding(2)
            }
            .padding(.top, 7)
            .padding(.bottom, 7)
            .frame(width: largeur)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(futur)
        .opacity(futur ? 0.85 : 1)
        .scrollTransition(.interactive, axis: .horizontal) { contenu, phase in
            // Chaque jour s'incline, rapetisse et s'estompe selon sa distance au centre (en jours : trois et demi d'un bord à l'autre).
            let distance = phase.value * 3.5, a = min(3.2, abs(distance))
            return contenu
                .rotation3DEffect(.degrees(-distance * 12), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                .scaleEffect(1 - a * 0.05)
                .opacity(1 - a * 0.07)
        }
        .accessibilityLabel("\(numero)\(part > 0 ? " : \(Int((part * 100).rounded())) % de l'objectif" : "")")
        .accessibilityAddTraits(actif ? .isSelected : [])
    }
}
