import SwiftUI
import AskesisCoeur

/// Les cartes des repas de l'écran Repas (`renderMeals`, `friseJourneeHTML`) : la frise de la journée, l'en-tête de chaque
/// repas (icône du moment, total, barre d'équilibre, macros), ses aliments, et l'invitation d'un repas vide.

extension ModeleRepas.Macro {
    var couleur: Color {
        switch self {
        case .proteines: return Theme.proteines
        case .glucides: return Theme.glucides
        case .lipides: return Theme.lipides
        }
    }
}

/// L'icône d'un repas : le moment de la journée, sur un dégradé à sa couleur (`repas-icone--breakfast`…).
struct IconeRepas: View {
    let repas: String
    var taille: CGFloat = 42

    static func symbole(_ repas: String) -> String {
        ["breakfast": "sunrise.fill", "lunch": "sun.max.fill", "snack": "cup.and.saucer.fill", "dinner": "moon.stars.fill"][repas] ?? "fork.knife"
    }

    static func couleurs(_ repas: String) -> [Color] {
        switch repas {
        case "breakfast": return [Color(red: 0.98, green: 0.75, blue: 0.14), Color(red: 0.98, green: 0.57, blue: 0.24)]
        case "lunch": return [Color(red: 0.20, green: 0.83, blue: 0.60), Color(red: 0.06, green: 0.73, blue: 0.51)]
        case "snack": return [Color(red: 0.98, green: 0.44, blue: 0.52), Color(red: 0.96, green: 0.25, blue: 0.37)]
        default: return [Color(red: 0.65, green: 0.55, blue: 0.98), Color(red: 0.39, green: 0.40, blue: 0.95)]
        }
    }

    /// Le pastel d'Olive de chaque repas : beurre le matin, pêche à midi, menthe à la collation, lavande le soir.
    static func pastel(_ repas: String) -> Pastel {
        switch repas {
        case "breakfast": return .beurre
        case "lunch": return .peche
        case "snack": return .menthe
        default: return .lavande
        }
    }

    var body: some View {
        let p = Self.pastel(repas)
        Image(systemName: Self.symbole(repas))
            .font(.system(size: taille * 0.44, weight: .bold))
            .foregroundStyle(p.texte)
            .frame(width: taille, height: taille)
            .background(p.fond, in: RoundedRectangle(cornerRadius: taille * 0.34, style: .continuous))
            .background(RoundedRectangle(cornerRadius: taille * 0.34, style: .continuous).fill(p.ombre).offset(y: 3))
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
                    Capsule().fill(Color.primary.opacity(0.08))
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
        .foregroundStyle(.secondary)
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .combine)
    }
}

/// L'en-tête d'un repas noté : l'icône, le nom et le nombre d'aliments (le toucher replie ou déplie la liste), le total, le
/// « + », puis la barre d'équilibre et les macros.
struct EnTeteRepas: View {
    let section: ModeleRepas.Section
    let replie: Bool
    let basculer: () -> Void
    let ajouter: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Button(action: basculer) {
                    HStack(spacing: 12) {
                        IconeRepas(repas: section.id)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(section.titre)
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundStyle(.primary)
                            HStack(spacing: 4) {
                                Text(section.nombre)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9, weight: .bold))
                                    .rotationEffect(.degrees(replie ? -90 : 0))
                            }
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(ModeleRepas.nombre(section.kcal))
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .contentTransition(.numericText())
                                .foregroundStyle(.primary)
                            Text("kcal").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(section.titre), \(section.nombre), \(ModeleRepas.nombre(section.kcal)) kcal")
                .accessibilityHint(replie ? "Déplie la liste des aliments" : "Replie la liste des aliments")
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
                        .foregroundStyle(.secondary)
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

/// « Ta journée » : un rond par repas, plein s'il est noté (le toucher y mène), en pointillés sinon (le toucher l'ajoute),
/// reliés par un fil qui avance avec les repas notés (`friseJourneeHTML`).
struct FriseJournee: View {
    let modele: ModeleRepas
    /// Le repas que propose l'heure (aujourd'hui seulement) : vide, son rond est corail, c'est là qu'on touche.
    var moment: String? = nil
    let toucher: (ModeleRepas.Section) -> Void

    private static let courts = ["breakfast": "Petit-déj", "lunch": "Midi", "snack": "Collation", "dinner": "Dîner"]

    var body: some View {
        let sections = modele.sections
        let faits = sections.filter { !$0.aliments.isEmpty }.count
        let dernier = sections.lastIndex { !$0.aliments.isEmpty } ?? 0
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Tes repas du jour").font(.system(size: 18, weight: .heavy, design: .rounded))
                Spacer()
                Text("\(faits)/\(sections.count) notés")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(Pastel.lavande.texte)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Pastel.lavande.fond, in: Capsule())
                    .contentTransition(.numericText())
            }
            ZStack(alignment: .topLeading) {
                GeometryReader { g in
                    let pas = g.size.width / CGFloat(max(1, sections.count))
                    let longueur = max(0, g.size.width - pas)
                    let avance = sections.count > 1 ? longueur * CGFloat(dernier) / CGFloat(sections.count - 1) : 0
                    Capsule().fill(Color.primary.opacity(0.08))
                        .frame(width: longueur, height: 4)
                        .offset(x: pas / 2, y: 21)
                    Capsule().fill(LinearGradient(colors: [Theme.accent.opacity(0.55), Theme.accent], startPoint: .leading, endPoint: .trailing))
                        .frame(width: avance, height: 4)
                        .offset(x: pas / 2, y: 21)
                        .animation(.spring(response: 0.7, dampingFraction: 0.85), value: dernier)
                }
                .frame(height: 52)
                HStack(alignment: .top, spacing: 0) {
                    ForEach(sections) { s in
                        Button { toucher(s) } label: {
                            EtapeFrise(section: s, court: Self.courts[s.id] ?? s.titre, duMoment: s.id == moment,
                                       conseil: modele.cibles.cible > 0 ? "≈\u{a0}" + ModeleRepas.conseil(cible: modele.cibles.cible, repas: s.id) : "")
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(s.aliments.isEmpty ? "\(s.titre), à ajouter" : "\(s.titre), \(ModeleRepas.nombre(s.kcal)) kcal")
                    }
                }
            }
        }
        .padding(16)
        .carteOlive(24)
    }
}

private struct EtapeFrise: View {
    let section: ModeleRepas.Section
    let court: String
    var duMoment = false
    let conseil: String

    var body: some View {
        let fait = !section.aliments.isEmpty
        VStack(spacing: 4) {
            ZStack {
                if fait {
                    let pastel = IconeRepas.pastel(section.id)
                    Circle().fill(pastel.ombre).offset(y: 3)
                    Circle().fill(pastel.fond)
                    Image(systemName: IconeRepas.symbole(section.id))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(pastel.texte)
                        .transition(.scale.combined(with: .opacity))
                } else if duMoment {
                    // Le repas du moment, encore vide : le + corail d'Olive.
                    PlusOlive(taille: 52)
                } else {
                    Circle().fill(Theme.carte)
                    Circle().strokeBorder(Color.primary.opacity(0.22), style: StrokeStyle(lineWidth: 1.6, dash: [4, 3.5]))
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 52, height: 52)
            .animation(.spring(response: 0.45, dampingFraction: 0.6), value: fait)
            Text(court)
                .font(.caption.weight(.bold))
                .foregroundStyle(fait ? Color.primary : Color.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(fait ? "\(ModeleRepas.nombre(section.kcal)) kcal" : conseil)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .contentShape(Rectangle())
    }
}
