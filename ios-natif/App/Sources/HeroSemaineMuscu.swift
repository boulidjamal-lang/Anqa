import SwiftUI
import UIKit
import AskesisCoeur

extension TeintesZones {
    /// Les mêmes couleurs, pour dessiner le corps (`COULEURS_ZONES`).
    static func uiCouleur(_ zone: String, sombre: Bool) -> UIColor? {
        switch zone {
        case "sous": return UIColor(hexa: sombre ? 0x6B7385 : 0x9AA3B2)
        case "mv": return UIColor(hexa: 0x4F7CFF)
        case "mev": return UIColor(hexa: sombre ? 0xC5E34A : 0xA0B81A)
        case "mav": return UIColor(hexa: sombre ? 0x10B981 : 0x0E9F6E)
        case "mrv": return UIColor(hexa: 0xFF453A)
        default: return nil
        }
    }
}

/// « Ta semaine » (Séance › Musculation) : le corps qui pivote, chaque muscle dans la couleur de sa zone de la semaine, le
/// nombre de séries et de séances, ceux qui sont en zone idéale ou à travailler (`renderVitrineMuscu`).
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
    private var texte: Color { sombre ? Color(uiColor: UIColor(hexa: 0xF4F6FF)) : Color(uiColor: UIColor(hexa: 0x0D1020)) }
    private var deFace: Bool { cos(angle * .pi / 180) >= 0 }

    private var couleurs: [String: UIColor] {
        var c: [String: UIColor] = [:]
        for (g, zone) in corps.zones { c[g] = TeintesZones.uiCouleur(zone, sombre: sombre) }
        return c
    }

    private func pluriel(_ n: Int, _ mot: String) -> String { "\(n) \(mot)\(n > 1 ? "s" : "")" }

    var body: some View {
        ZStack(alignment: .topLeading) {
            fond
            CorpsPivot(femme: femme, couleurs: couleurs, angle: $angle)
                .frame(width: 210, height: 300)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .offset(x: 6, y: 26)
            contenu
                .allowsHitTesting(false)
            Button {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.78)) { angle = (angle / 180).rounded() * 180 + 180 }
            } label: {
                Label(deFace ? "Dos" : "Face", systemImage: "arrow.triangle.2.circlepath")
                    .font(.system(size: 12, weight: .bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(sombre ? Color.white.opacity(0.14) : Color.black.opacity(0.07)))
                    .foregroundStyle(texte)
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            .padding(14)
            .accessibilityLabel(deFace ? "Voir le dos" : "Voir l'avant")
        }
        .frame(maxWidth: .infinity, minHeight: 330, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .onTapGesture(perform: ouvrir)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Ouvre le détail de la musculation dans Progrès")
        .task { await laisserVoirQuilPivote() }
        // Pour les captures : le corps vu de dos.
        .onAppear { if demonstration == "seance-dos" { angle = 180 } }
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
            LinearGradient(colors: sombre ? [Color(uiColor: UIColor(hexa: 0x0B1020)), Color(uiColor: UIColor(hexa: 0x070A14))]
                                          : [Color(uiColor: UIColor(hexa: 0xE9F6FF)), Color(uiColor: UIColor(hexa: 0xF4F1FF))], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Color(red: 34 / 255, green: 211 / 255, blue: 238 / 255).opacity(sombre ? 0.35 : 0.30), .clear], center: UnitPoint(x: 0.78, y: 0.40), startRadius: 0, endRadius: 230)
            RadialGradient(colors: [Color(red: 167 / 255, green: 139 / 255, blue: 250 / 255).opacity(sombre ? 0.30 : 0.28), .clear], center: UnitPoint(x: 0.10, y: 0.90), startRadius: 0, endRadius: 200)
        }
    }

    private var contenu: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(corps.libelle) · Musculation".uppercased())
                .font(.system(size: 11, weight: .heavy))
                .tracking(1.6)
                .opacity(0.7)
            Text("Ta semaine")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .tracking(-1.2)
                .padding(.top, 4)
            if corps.series > 0 {
                Text("\(corps.series)")
                    .font(.system(size: 86, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .tracking(-4)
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
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(corps.seriesPrecedentes)").font(.system(size: 44, weight: .heavy, design: .rounded)).monospacedDigit()
                        Text("\(corps.seriesPrecedentes > 1 ? "séries" : "série") · \(pluriel(corps.seancesPrecedentes, "séance"))")
                            .font(.system(size: 14, weight: .heavy)).opacity(0.75)
                    }
                }
                .padding(.top, 18)
            } else {
                Text("Ta première série de la semaine allume le corps.")
                    .font(.system(size: 14, weight: .bold))
                    .opacity(0.75)
                    .frame(maxWidth: 190, alignment: .leading)
                    .padding(.top, 18)
            }
            puces
                .padding(.top, 22)
            if corps.series > 0 { legende.padding(.top, 12) }
            Spacer(minLength: 0)
        }
        .foregroundStyle(texte)
        .padding(.horizontal, 16)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func puce(_ contenu: some View) -> some View {
        contenu
            .font(.system(size: 12.5, weight: .bold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(sombre ? Color.white.opacity(0.08) : Color.white.opacity(0.6)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(sombre ? Color.white.opacity(0.12) : Color.black.opacity(0.08), lineWidth: 1))
    }

    private func pastille(_ zone: String) -> some View {
        let c = Color(uiColor: TeintesZones.uiCouleur(zone, sombre: sombre) ?? .gray)
        return Circle().fill(c).frame(width: 8, height: 8).shadow(color: c, radius: 5)
    }

    private var puces: some View {
        VStack(alignment: .leading, spacing: 8) {
            // La phrase d'attente a sa propre ligne : dans la grille des puces elle gardait sa largeur d'une ligne et sortait de la carte.
            if corps.series == 0 && corps.seriesPrecedentes > 0 {
                puce(Text("Ta semaine démarre à ta première série : le corps s'allume au fil des séances.").multilineTextAlignment(.leading))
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
                .foregroundStyle(sombre ? Color.white.opacity(0.62) : Color.black.opacity(0.55))
            }
        }
        .frame(maxWidth: 230, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Légende des couleurs : trop peu, entretien, progression, zone idéale, trop")
    }
}
