import SwiftUI
import UIKit
import AskesisCoeur

extension TeintesZones {
    /// Les mêmes couleurs, pour dessiner le corps (`COULEURS_ZONES`).
    static func uiCouleur(_ zone: String, sombre: Bool) -> UIColor? {
        switch zone {
        // Plus clair qu'un muscle au repos (en sombre) : « trop peu » se distingue de « rien ».
        case "sous": return UIColor(hexa: sombre ? 0x9BA5BA : 0x9AA3B2)
        case "mv": return UIColor(hexa: 0x4F7CFF)
        case "mev": return UIColor(hexa: sombre ? 0xC5E34A : 0xA0B81A)
        case "mav": return UIColor(hexa: sombre ? 0x10B981 : 0x0E9F6E)
        case "mrv": return UIColor(hexa: 0xFF453A)
        default: return nil
        }
    }
}

/// « Ta semaine » (Séance › Musculation) : le corps qui pivote, des cheveux aux pieds, chaque muscle dans la couleur de sa zone
/// de la semaine ; à sa gauche, le nombre de séries et de séances, les muscles en zone idéale ou à travailler ; dessous, la
/// légende et le demi-tour (`renderVitrineMuscu`).
struct HeroSemaineMuscu: View {
    let corps: Carnet.CorpsSemaine
    let femme: Bool
    let ouvrir: () -> Void
    @State private var angle = 0.0
    @AppStorage("corps_pivot_vu") private var indiceVu = false
    @Environment(\.colorScheme) private var schema
    @Environment(\.ecranDeDemonstration) private var demonstration
    @Environment(\.accessibilityReduceMotion) private var sansMouvement

    private var sombre: Bool { schema == .dark }
    private var texte: Color { Theme.encre }
    private var deFace: Bool { cos(angle * .pi / 180) >= 0 }

    private var couleurs: [String: UIColor] {
        var c: [String: UIColor] = [:]
        for (g, zone) in corps.zones { c[g] = TeintesZones.uiCouleur(zone, sombre: sombre) }
        return c
    }

    private func pluriel(_ n: Int, _ mot: String) -> String { "\(n) \(mot)\(n > 1 ? "s" : "")" }

    /// La colonne des chiffres ; le corps prend toute la largeur qui reste.
    private static let colonne: CGFloat = 172

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 0) {
                chiffres
                    .frame(width: Self.colonne, alignment: .leading)
                    .allowsHitTesting(false)
                CorpsPivot(femme: femme, couleurs: couleurs, angle: $angle)
                    .aspectRatio(0.5, contentMode: .fit)
                    .frame(maxWidth: 190)
                    .frame(maxWidth: .infinity)
            }
            HStack(alignment: .bottom, spacing: 4) {
                if corps.series > 0 { legende.allowsHitTesting(false).layoutPriority(1) }
                Spacer(minLength: 0)
                demiTour
            }
            .padding(.trailing, 8)
        }
        .foregroundStyle(texte)
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .padding(.top, 20)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background { fond }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        // Le relief d'Olive : l'ombre pleine de la tuile, de sa teinte.
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Pastel.ciel.ombre).offset(y: 4))
        .contentShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .onTapGesture(perform: ouvrir)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Ouvre le détail de la musculation dans Progrès")
        .task { await laisserVoirQuilPivote() }
        // Pour les captures : le corps vu de dos.
        .onAppear { if ["seance-dos", "seance-femme-dos"].contains(demonstration ?? "") { angle = 180 } }
    }

    private var demiTour: some View {
        Button {
            withAnimation(.spring(response: 0.55, dampingFraction: 0.78)) { angle = (angle / 180).rounded() * 180 + 180 }
        } label: {
            // Pas un `Label` : dans une liste, il range son texte dans une colonne et le perdait ici.
            HStack(spacing: 5) {
                Image(systemName: "arrow.triangle.2.circlepath")
                Text(deFace ? "Dos" : "Face")
            }
                .font(.system(size: 12, weight: .bold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(Theme.carte.opacity(sombre ? 0.35 : 0.75)))
                .foregroundStyle(texte)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel(deFace ? "Voir le dos" : "Voir l'avant")
    }

    /// Une seule fois sur l'appareil, il se retourne tout seul puis revient, pour montrer qu'il pivote.
    private func laisserVoirQuilPivote() async {
        guard !indiceVu, !sansMouvement, demonstration == nil, angle == 0 else { return }
        try? await Task.sleep(for: .milliseconds(700))
        guard !Task.isCancelled, angle == 0 else { return }
        indiceVu = true
        withAnimation(.spring(response: 0.7, dampingFraction: 0.8)) { angle = 180 }
        try? await Task.sleep(for: .milliseconds(1900))
        guard !Task.isCancelled, angle == 180 else { return }
        withAnimation(.spring(response: 0.7, dampingFraction: 0.8)) { angle = 360 }
    }

    private var fond: some View {
        ZStack {
            Pastel.ciel.fond
            RadialGradient(colors: [Theme.carte.opacity(sombre ? 0.10 : 0.55), .clear], center: UnitPoint(x: 0.78, y: 0.40), startRadius: 0, endRadius: 230)
            RadialGradient(colors: [Pastel.lavande.fond.opacity(sombre ? 0.6 : 0.9), .clear], center: UnitPoint(x: 0.10, y: 0.90), startRadius: 0, endRadius: 200)
        }
    }

    private var chiffres: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Plus long que la colonne : il passe à côté de la tête, sans la toucher.
            Text("\(corps.libelle) · Musculation".uppercased())
                .font(.system(size: 11, weight: .heavy))
                .tracking(1.6)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(Pastel.ciel.texte)
                .frame(width: 208, alignment: .leading)
                .frame(width: Self.colonne, alignment: .leading)
            Text("Ta semaine")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .tracking(-1.2)
                .fixedSize()
                .padding(.top, 4)
            if corps.series > 0 {
                Text("\(corps.series)")
                    .font(.system(size: 86, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .tracking(-4)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(LinearGradient(colors: [texte, texte.opacity(0.3)], startPoint: .top, endPoint: .bottom))
                    .padding(.top, 14)
                    .contentTransition(.numericText())
                Text("\(corps.series > 1 ? "séries" : "série") · \(pluriel(corps.seances, "séance"))")
                    .font(.system(size: 15, weight: .heavy))
                    .opacity(0.75)
                    .padding(.top, 2)
            } else if corps.seriesPrecedentes > 0 {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Semaine passée").font(.system(size: 12, weight: .bold)).opacity(0.7)
                    Text("\(corps.seriesPrecedentes)").font(.system(size: 44, weight: .heavy, design: .rounded)).monospacedDigit()
                    Text("\(corps.seriesPrecedentes > 1 ? "séries" : "série") · \(pluriel(corps.seancesPrecedentes, "séance"))")
                        .font(.system(size: 14, weight: .heavy)).opacity(0.75)
                }
                .padding(.top, 18)
            } else {
                Text("Ta première série de la semaine allume le corps.")
                    .font(.system(size: 14, weight: .bold))
                    .opacity(0.75)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 18)
            }
            puces
                .padding(.top, 20)
        }
    }

    private func puce(_ contenu: some View) -> some View {
        contenu
            .font(.system(size: 12.5, weight: .bold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.carte.opacity(sombre ? 0.35 : 0.75)))
    }

    private func pastille(_ zone: String) -> some View {
        let c = Color(uiColor: TeintesZones.uiCouleur(zone, sombre: sombre) ?? .gray)
        return Circle().fill(c).frame(width: 8, height: 8).shadow(color: c, radius: 5)
    }

    private var puces: some View {
        VStack(alignment: .leading, spacing: 8) {
            // La phrase d'attente a sa propre ligne : dans la grille des puces elle gardait sa largeur d'une ligne et sortait de la carte.
            if corps.series == 0 && corps.seriesPrecedentes > 0 {
                puce(Text("Ta semaine démarre à ta première série : le corps s'allume au fil des séances.").multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true))
            }
            puces2
        }
    }

    private var puces2: some View {
        Flux(espace: 8) {
            if corps.series > 0 {
                puce(HStack(spacing: 7) { pastille("mav"); Text("\(corps.enZoneIdeale)").font(.system(size: 15, weight: .heavy)); Text("en zone idéale") })
                puce(HStack(spacing: 7) { pastille("sous"); Text("\(corps.aTravailler)").font(.system(size: 15, weight: .heavy)); Text("à travailler") })
            }
            if corps.records > 0 {
                puce(HStack(spacing: 6) {
                    Image(systemName: "trophy.fill").font(.system(size: 12)).foregroundStyle(Color(uiColor: UIColor(hexa: 0xF59E0B)))
                    Text("\(corps.records)").font(.system(size: 15, weight: .heavy))
                    Text("record\(corps.records > 1 ? "s" : "") ce mois")
                })
            }
        }
    }

    private var legende: some View {
        Flux(espace: 12) {
            ForEach(["sous", "mv", "mev", "mav", "mrv"], id: \.self) { zone in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 3).fill(Color(uiColor: TeintesZones.uiCouleur(zone, sombre: sombre) ?? .gray)).frame(width: 8, height: 8)
                    Text(ZonesVolume.infos[zone]?.court ?? "")
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Pastel.ciel.texte)
            }
        }
        .frame(maxWidth: 230, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Légende des couleurs : trop peu, entretien, progression, zone idéale, trop")
    }
}
