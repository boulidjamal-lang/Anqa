import SwiftUI
import AskesisCoeur

/// Les repas de l'écran Repas (`renderMeals`, `friseJourneeHTML`) : la frise de la journée, repas repliés ; l'en-tête d'un repas ouvert
/// (icône du moment, total, barre d'équilibre, macros), ses aliments.

extension ModeleRepas.Macro {
    var couleur: Color {
        switch self {
        case .proteines: return Theme.proteines
        case .glucides: return Theme.glucides
        case .lipides: return Theme.lipides
        }
    }
}

/// L'icône d'un repas : le moment de la journée, à l'encre sur une tuile sable.
struct IconeRepas: View {
    let repas: String
    var taille: CGFloat = 42

    static func symbole(_ repas: String) -> String {
        ["breakfast": "sunrise.fill", "lunch": "sun.max.fill", "snack": "cup.and.saucer.fill", "dinner": "moon.stars.fill"][repas] ?? "fork.knife"
    }

    var body: some View {
        Image(systemName: Self.symbole(repas))
            .font(.system(size: taille * 0.44, weight: .bold))
            .foregroundStyle(Theme.encre)
            .frame(width: taille, height: taille)
            .background(Pastel.sable.fond, in: RoundedRectangle(cornerRadius: taille * 0.34, style: .continuous))
            .background(RoundedRectangle(cornerRadius: taille * 0.34, style: .continuous).fill(Pastel.sable.ombre).offset(y: 3))
            .accessibilityHidden(true)
    }
}

/// La part des calories de chaque macro du repas, en une barre fine (`repas-equilibre`).
struct BarreEquilibre: View {
    let proteines: Double
    let glucides: Double
    let lipides: Double

    var body: some View {
        GeometryReader { g in
            let largeur = max(0, g.size.width - 4)
            HStack(spacing: 2) {
                if proteines + glucides + lipides > 0 {
                    if proteines > 0 { Capsule().fill(Theme.proteines).frame(width: max(3, largeur * proteines)) }
                    if glucides > 0 { Capsule().fill(Theme.glucides).frame(width: max(3, largeur * glucides)) }
                    if lipides > 0 { Capsule().fill(Theme.lipides).frame(width: max(3, largeur * lipides)) }
                } else {
                    Capsule().fill(Theme.creux)
                }
            }
            .frame(width: g.size.width, alignment: .leading)
        }
        .frame(height: 5)
        .animation(.snappy, value: proteines)
        .animation(.snappy, value: lipides)
        .accessibilityHidden(true)
    }
}

/// « • 32 g prot. • 45 g gluc. • 12 g lip. » sous la barre (`repas-macros`).
struct LegendeMacros: View {
    let legende: [String]
    private let couleurs = [Theme.proteines, Theme.glucides, Theme.lipides]

    var body: some View {
        HStack(spacing: 14) {
            ForEach(Array(legende.enumerated()), id: \.offset) { i, texte in
                HStack(spacing: 6) {
                    Circle().fill(couleurs[min(i, couleurs.count - 1)]).frame(width: 7, height: 7)
                    Text(texte)
                }
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(Theme.gris)
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .combine)
    }
}

/// L'en-tête d'un repas ouvert : l'icône, le nom et le nombre d'aliments (le toucher le replie), le total, le « + », puis la barre
/// d'équilibre et les macros.
struct EnTeteRepas: View {
    let section: ModeleRepas.Section
    let replier: () -> Void
    let ajouter: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Button(action: replier) {
                    HStack(spacing: 12) {
                        IconeRepas(repas: section.id)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(section.titre)
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.encre)
                            HStack(spacing: 4) {
                                Text(section.nombre)
                                Image(systemName: "chevron.up").font(.system(size: 9, weight: .bold))
                            }
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.gris)
                        }
                        Spacer(minLength: 8)
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(ModeleRepas.nombre(section.kcal))
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .contentTransition(.numericText())
                                .foregroundStyle(Theme.encre)
                            Text("kcal").font(.caption.weight(.semibold)).foregroundStyle(Theme.gris)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pose)
                .accessibilityLabel("\(section.titre), \(section.nombre), \(ModeleRepas.nombre(section.kcal)) kcal")
                .accessibilityHint("Replie ce repas")
                BoutonPlusRepas(action: ajouter)
                    .accessibilityLabel("Ajouter un aliment : \(section.titre)")
            }
            BarreEquilibre(proteines: section.equilibre.proteines, glucides: section.equilibre.glucides, lipides: section.equilibre.lipides)
            LegendeMacros(legende: section.legende)
        }
        .padding(.vertical, 6)
        // Le trait sous l'en-tête part du bord du contenu, comme ceux des aliments.
        .alignmentGuide(.listRowSeparatorLeading) { d in d[.leading] }
    }
}

/// Le « + » d'un repas : un rond teinté, avec une zone de toucher plus large que lui.
struct BoutonPlusRepas: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PlusOlive()
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Le « + » d'Olive : un rond corail en relief, la croix blanche.
struct PlusOlive: View {
    var taille: CGFloat = 38

    var body: some View {
        Image(systemName: "plus")
            .font(.system(size: taille * 0.45, weight: .heavy))
            .foregroundStyle(.white)
            .frame(width: taille, height: taille)
            .background(Theme.corail, in: Circle())
            .background(Circle().fill(Theme.corailOmbre).offset(y: 3))
            .accessibilityHidden(true)
    }
}

/// Un repas encore vide : une invitation à l'ajouter, sur une ligne, avec ce qu'il conseille de manger (`meal-card--vide`).
struct RepasVide: View {
    let section: ModeleRepas.Section
    let conseil: String?
    let ajouter: () -> Void

    var body: some View {
        Button(action: ajouter) {
            HStack(spacing: 12) {
                IconeRepas(repas: section.id, taille: 36)
                    .saturation(0.85)
                VStack(alignment: .leading, spacing: 1) {
                    Text(section.invitation)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.gris)
                    if let conseil {
                        Text(conseil + " pour ce repas").font(.caption).foregroundStyle(.tertiary)
                    }
                }
                Spacer(minLength: 8)
                PlusOlive()
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(section.invitation)
    }
}

/// Le fond d'un repas vide : un cadre en pointillés, sans carte pleine.
struct FondRepasVide: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(Theme.gris.opacity(0.35), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
            .background(Theme.fond)
    }
}

/// « Tes repas du jour » : un rond par repas, plein s'il est noté (le toucher l'ouvre dessous, ou le replie), en pointillés sinon (le
/// toucher l'ajoute), reliés par un fil qui avance avec les repas notés (`friseJourneeHTML`).
struct FriseJournee: View {
    let modele: ModeleRepas
    /// Son titre et le compte des repas notés (sans eux sur un petit iPhone).
    var titre = true
    /// Les repas ouverts, dont les aliments se lisent dessous.
    var ouverts: Set<String> = []
    /// Le repas que propose l'heure (aujourd'hui seulement) : vide, son rond est corail, c'est là qu'on touche.
    var moment: String? = nil
    let toucher: (ModeleRepas.Section) -> Void

    private static let courts = ["breakfast": "Petit-déj", "lunch": "Midi", "snack": "Collation", "dinner": "Dîner"]

    var body: some View {
        let sections = modele.sections
        let faits = sections.filter { !$0.aliments.isEmpty }.count
        let dernier = sections.lastIndex { !$0.aliments.isEmpty } ?? 0
        VStack(alignment: .leading, spacing: 10) {
            if titre {
                HStack(alignment: .firstTextBaseline) {
                    Text("Tes repas du jour").font(.system(size: 18, weight: .heavy, design: .rounded))
                    Spacer()
                    Text("\(faits)/\(sections.count) notés")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.encre)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Pastel.sable.fond, in: Capsule())
                        .contentTransition(.numericText())
                }
            }
            ZStack(alignment: .topLeading) {
                GeometryReader { g in
                    let pas = g.size.width / CGFloat(max(1, sections.count))
                    let longueur = max(0, g.size.width - pas)
                    let avance = sections.count > 1 ? longueur * CGFloat(dernier) / CGFloat(sections.count - 1) : 0
                    Capsule().fill(Theme.creux)
                        .frame(width: longueur, height: 4)
                        .offset(x: pas / 2, y: 21)
                    Capsule().fill(LinearGradient(colors: Degrade.olive, startPoint: .leading, endPoint: .trailing))
                        .frame(width: avance, height: 4)
                        .offset(x: pas / 2, y: 21)
                        .animation(.spring(response: 0.7, dampingFraction: 0.85), value: dernier)
                }
                .frame(height: 52)
                HStack(alignment: .top, spacing: 0) {
                    ForEach(sections) { s in
                        Button { toucher(s) } label: {
                            EtapeFrise(section: s, court: Self.courts[s.id] ?? s.titre, duMoment: s.id == moment, ouvert: ouverts.contains(s.id),
                                       conseil: modele.conseilCourt(s.id))
                        }
                        .buttonStyle(.pose)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(s.aliments.isEmpty ? "\(s.titre), à ajouter\(modele.conseil(s.id).map { ", " + $0.replacingOccurrences(of: "≈", with: "environ") } ?? "")" : "\(s.titre), \(ModeleRepas.nombre(s.kcal)) kcal")
                        .accessibilityHint(s.aliments.isEmpty ? "" : ouverts.contains(s.id) ? "Replie ce repas" : "Montre ses aliments")
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .carteOlive(24)
        // La place de son ombre : la ligne de la liste la couperait.
        .padding(.bottom, 4)
    }
}

private struct EtapeFrise: View {
    let section: ModeleRepas.Section
    let court: String
    var duMoment = false
    var ouvert = false
    let conseil: String

    var body: some View {
        let fait = !section.aliments.isEmpty
        VStack(spacing: 4) {
            ZStack {
                if fait {
                    Circle().fill(Pastel.sable.ombre).offset(y: 3)
                    Circle().fill(Pastel.sable.fond)
                    Image(systemName: IconeRepas.symbole(section.id))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Theme.encre)
                        .transition(.scale.combined(with: .opacity))
                } else if duMoment {
                    // Le repas du moment, encore vide : le + corail d'Olive.
                    PlusOlive(taille: 52)
                } else {
                    Circle().fill(Theme.carte)
                    Circle().strokeBorder(Theme.encre.opacity(0.22), style: StrokeStyle(lineWidth: 1.6, dash: [4, 3.5]))
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.gris)
                }
            }
            .frame(width: 52, height: 52)
            .animation(.spring(response: 0.45, dampingFraction: 0.6), value: fait)
            // Ouvert : cerclé d'encre, comme un choix.
            .overlay { Circle().strokeBorder(Theme.encre, lineWidth: 2.5).padding(-4).opacity(fait && ouvert ? 1 : 0) }
            // Des hauteurs fixes : la page compte dessus pour tenir entière à l'écran (`DispositionJour`).
            Text(court)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(fait ? Theme.encre : Theme.gris)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(height: 15)
            HStack(spacing: 2) {
                Text(fait ? "\(ModeleRepas.nombre(section.kcal)) kcal" : conseil)
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if fait {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .rotationEffect(.degrees(ouvert ? 180 : 0))
                }
            }
            .frame(height: 14)
            .foregroundStyle(Theme.gris)
        }
        .animation(.snappy(duration: 0.25), value: ouvert)
        .contentShape(Rectangle())
    }
}
