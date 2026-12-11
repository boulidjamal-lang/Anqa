import SwiftUI
import AskesisCoeur

/// La carte « Coach du jour » de l'écran Repas : le constat principal s'écrit mot à mot, comme une réponse qu'on tape
/// (sauf mouvement réduit, ou si c'est déjà le texte montré), avec son action ; « Voir l'analyse complète » déplie les autres.
struct CarteCoach: View {
    let constats: [ConstatCoach]
    /// Le dernier message écrit à l'écran : le même ne se réécrit pas à chaque retour sur Repas.
    @Binding var dejaEcrit: String
    let agir: (ActionCoach) -> Void

    @Environment(\.accessibilityReduceMotion) private var mouvementReduit
    @Environment(\.colorScheme) private var schema
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var ouverte = false
    /// Les mots du message principal déjà écrits (`Int.max` : tout).
    @State private var mots: Int
    @State private var penseEncore = false

    init(constats: [ConstatCoach], dejaEcrit: Binding<String>, agir: @escaping (ActionCoach) -> Void) {
        self.constats = constats
        _dejaEcrit = dejaEcrit
        self.agir = agir
        _mots = State(initialValue: dejaEcrit.wrappedValue == constats.first?.texte ? .max : 0)
        _penseEncore = State(initialValue: dejaEcrit.wrappedValue != constats.first?.texte)
    }

    private var principal: ConstatCoach? { constats.first }
    private var autres: [ConstatCoach] { Array(constats.dropFirst().prefix(6)) }

    var body: some View {
        if let principal {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 34, height: 34)
                    .background(Theme.accent.opacity(0.14), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 9) {
                    Text("COACH DU JOUR")
                        .font(.system(size: 11, weight: .heavy))
                        .tracking(0.8)
                        .foregroundStyle(.secondary)
                    messagePrincipal(principal)
                    if let action = principal.action { bouton(action, petit: false) }
                    if !autres.isEmpty {
                        Button {
                            withAnimation(.easeInOut(duration: 0.22)) { ouverte.toggle() }
                        } label: {
                            HStack(spacing: 6) {
                                Text(ouverte ? "Masquer l'analyse" : "Voir l'analyse complète")
                                Text("\(autres.count)")
                                    .font(.system(size: 11, weight: .heavy))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Theme.accent.opacity(0.14), in: Capsule())
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 11, weight: .bold))
                                    .rotationEffect(.degrees(ouverte ? 180 : 0))
                            }
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(Theme.accent)
                        }
                        .buttonStyle(.plain)
                        .accessibilityValue(ouverte ? "déplié" : "replié")
                    }
                    if ouverte {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(autres) { c in ligne(c) }
                        }
                        .padding(.top, 2)
                        .transition(.opacity)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(LinearGradient(colors: [Theme.accent.opacity(schema == .dark ? 0.20 : 0.10), Color(uiColor: .secondarySystemGroupedBackground)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            )
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.accent.opacity(0.16), lineWidth: 1))
            .task(id: principal.texte) { await ecrire(principal) }
            .onAppear { if demonstration == "coach" { ouverte = true } }
        }
    }

    @ViewBuilder
    private func messagePrincipal(_ c: ConstatCoach) -> some View {
        if penseEncore {
            Text("• • •")
                .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(.secondary)
                .accessibilityLabel(c.texteBrut)
        } else {
            Text(CarteCoach.attribue(c, jusqu: mots))
                .font(.system(size: 15.5))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(c.texteBrut)
        }
    }

    private func ligne(_ c: ConstatCoach) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: CarteCoach.symbole(c.icone))
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.accent)
                .frame(width: 24, height: 24)
                .background(Theme.accent.opacity(0.12), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(CarteCoach.attribue(c, jusqu: .max))
                    .font(.system(size: 14))
                    .fixedSize(horizontal: false, vertical: true)
                if let a = c.action { bouton(a, petit: true) }
            }
        }
    }

    private func bouton(_ a: ActionCoach, petit: Bool) -> some View {
        Button { agir(a) } label: {
            Text(a.libelle)
                .font(.system(size: petit ? 12.5 : 14, weight: .semibold))
                .padding(.horizontal, petit ? 10 : 14)
                .padding(.vertical, petit ? 5 : 8)
                .background(Theme.accent.opacity(0.14), in: Capsule())
                .foregroundStyle(Theme.accent)
        }
        .buttonStyle(.plain)
    }

    /// Un nouveau message s'écrit : trois points le temps de « réfléchir », puis les mots apparaissent un à un.
    private func ecrire(_ c: ConstatCoach) async {
        if c.texte == dejaEcrit || mouvementReduit {
            dejaEcrit = c.texte
            penseEncore = false
            mots = .max
            return
        }
        dejaEcrit = c.texte
        mots = 0
        penseEncore = true
        try? await Task.sleep(for: .milliseconds(520))
        if Task.isCancelled { return }
        penseEncore = false
        let total = CarteCoach.decouper(c).count
        let pas = max(14, min(45, 1100 / max(1, total)))
        for i in 1...max(1, total) {
            mots = i
            try? await Task.sleep(for: .milliseconds(pas))
            if Task.isCancelled { return }
        }
        mots = .max
    }

    // MARK: Le texte

    private struct Morceau {
        let texte: String
        let gras: Bool
        let mot: Bool
    }

    /// Le texte du constat en morceaux : des mots et les blancs entre eux, gras ou non.
    private static func decouper(_ c: ConstatCoach) -> [Morceau] {
        var liste: [Morceau] = []
        for s in c.segments {
            var courant = "", blanc: Bool?
            for ch in s.texte {
                let b = ch.isWhitespace
                if blanc == nil || blanc == b { courant.append(ch); blanc = b }
                else {
                    liste.append(Morceau(texte: courant, gras: s.gras, mot: blanc == false))
                    courant = String(ch)
                    blanc = b
                }
            }
            if !courant.isEmpty { liste.append(Morceau(texte: courant, gras: s.gras, mot: blanc == false)) }
        }
        return liste.filter(\.mot)
    }

    /// Le texte, écrit jusqu'au `n`-ième mot (`Int.max` : en entier), le gras en gras.
    static func attribue(_ c: ConstatCoach, jusqu n: Int) -> AttributedString {
        var sortie = AttributedString()
        var vus = 0
        for s in c.segments {
            var courant = "", blanc: Bool?
            func pousser() {
                guard !courant.isEmpty else { return }
                if blanc == false { vus += 1 }
                if vus <= n {
                    var a = AttributedString(courant)
                    if s.gras { a.inlinePresentationIntent = .stronglyEmphasized }
                    sortie.append(a)
                }
                courant = ""
            }
            for ch in s.texte {
                let b = ch.isWhitespace
                if blanc != nil && blanc != b { pousser() }
                courant.append(ch)
                blanc = b
            }
            pousser()
        }
        return sortie
    }

    /// L'icône d'un constat (`ICONES_COACH`).
    static func symbole(_ cle: String) -> String {
        switch cle {
        case "proteines": return "bolt.fill"
        case "eau": return "drop.fill"
        case "pas": return "figure.walk"
        case "seance": return "dumbbell.fill"
        case "record": return "trophy.fill"
        case "repos": return "moon.fill"
        case "volume": return "chart.bar.fill"
        case "cardio": return "waveform.path.ecg"
        case "poids": return "scalemass.fill"
        case "serie": return "flame.fill"
        case "bravo": return "checkmark.circle.fill"
        default: return "fork.knife"
        }
    }
}

/// Une recette ouverte depuis le coach.
struct RecetteDuCoach: Identifiable {
    let id = UUID()
    let modele: ModeleRecettes
}
