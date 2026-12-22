import SwiftUI
import AskesisCoeur

/// La carte « Coach du jour » de l'écran Repas : le constat principal s'écrit mot à mot, comme une réponse qu'on tape
/// (sauf mouvement réduit, ou si c'est déjà le texte montré), avec son action ; « Voir l'analyse complète » ouvre tous les
/// conseils dans un volet qui monte du bas, la carte ne bouge pas.
struct CarteCoach: View {
    let constats: [ConstatCoach]
    /// Le dernier message écrit à l'écran : le même ne se réécrit pas à chaque retour sur Repas.
    @Binding var dejaEcrit: String
    let agir: (ActionCoach) -> Void
    /// Ouvre la conversation avec Olive (`nil` : pas de bouton).
    var discuter: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var mouvementReduit
    @Environment(\.colorScheme) private var schema
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var ouverte = false
    /// Les mots du message principal déjà écrits (`Int.max` : tout).
    @State private var mots: Int
    @State private var penseEncore = false
    /// La plus grande hauteur prise depuis qu'elle est là : la carte ne rétrécit plus.
    @State private var hauteur: CGFloat = 0

    init(constats: [ConstatCoach], dejaEcrit: Binding<String>, agir: @escaping (ActionCoach) -> Void, discuter: (() -> Void)? = nil) {
        self.constats = constats
        _dejaEcrit = dejaEcrit
        self.agir = agir
        self.discuter = discuter
        _mots = State(initialValue: dejaEcrit.wrappedValue == constats.first?.texte ? .max : 0)
        _penseEncore = State(initialValue: dejaEcrit.wrappedValue != constats.first?.texte)
    }

    private var principal: ConstatCoach? { constats.first }
    private var autres: [ConstatCoach] { Array(constats.dropFirst().prefix(6)) }

    var body: some View {
        if let principal {
            HStack(alignment: .top, spacing: 10) {
                // Olive parle : c'est elle, le coach du jour.
                Olive(humeur: .contente, salue: true, taille: 66)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Olive")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundStyle(Pastel.beurre.texte)
                        .accessibilityLabel("Olive, ta coach du jour")
                    messagePrincipal(principal)
                        .padding(.top, 4)
                    if let action = principal.action { bouton(action, petit: false).padding(.top, 9) }
                    if let discuter { BoutonDiscuterOlive(action: discuter).padding(.top, 10) }
                    // L'analyse complète s'ouvre dans un volet qui monte du bas : la carte ne change pas de taille, la page
                    // ne bouge pas.
                    if !autres.isEmpty { boutonDeplier.padding(.top, 9) }
                }
            }
            // Le message change à chaque verre d'eau, à chaque aliment : la carte garde sa hauteur, sinon les boutons du dessous
            // bougent sous le doigt et on en touche un autre.
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { hauteur = max(hauteur, $0) }
            .frame(minHeight: hauteur, alignment: .top)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .tuilePastel(.beurre, rayon: 26)
            .task(id: principal.texte) { await ecrire(principal) }
            .onAppear { if demonstration == "coach" { ouverte = true } }
            .sheet(isPresented: $ouverte) { feuilleAnalyse(principal) }
        }
    }

    private var boutonDeplier: some View {
        Button { ouverte = true } label: {
            HStack(spacing: 6) {
                Text("Voir l'analyse complète")
                Text("\(autres.count)")
                    .font(.system(size: 11, weight: .heavy))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Theme.accent.opacity(0.14), in: Capsule())
                Image(systemName: "chevron.up")
                    .font(.system(size: 11, weight: .bold))
            }
            .font(.system(size: 13.5, weight: .semibold))
            .foregroundStyle(Theme.accent)
            .frame(minHeight: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Ouvre tous les conseils d'Olive")
    }

    /// Le volet de l'analyse complète : le conseil principal, puis les autres, un trait entre chacun. Une action ferme le
    /// volet d'abord (elle peut ouvrir une autre fenêtre).
    private func feuilleAnalyse(_ principal: ConstatCoach) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .center, spacing: 12) {
                        Olive(humeur: .contente, salue: false, taille: 52)
                        Text("Ce que je vois aujourd'hui")
                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                            .foregroundStyle(Theme.encre)
                    }
                    .padding(.bottom, 14)
                    ForEach(Array(([principal] + autres).enumerated()), id: \.element.id) { i, c in
                        if i > 0 { trait }
                        ligne(c, depuisFeuille: true).padding(.vertical, 13)
                    }
                }
                .padding(18)
                .tuilePastel(.beurre, rayon: 26)
                .padding(16)
            }
            .background(Theme.fond)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { ouverte = false }.foregroundStyle(Theme.accent)
                }
            }
            .navigationTitle("L'analyse d'Olive")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var trait: some View {
        Rectangle()
            .fill(Theme.encre.opacity(schema == .dark ? 0.12 : 0.08))
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    private func messagePrincipal(_ c: ConstatCoach) -> some View {
        ZStack(alignment: .topLeading) {
            // Le message entier, invisible, prend tout de suite sa place : rien ne bouge pendant qu'il s'écrit.
            texte(c, jusqu: .max)
                .opacity(0)
                .accessibilityHidden(true)
            if penseEncore {
                Text("• • •")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(c.texteBrut)
            } else {
                texte(c, jusqu: mots)
                    .accessibilityLabel(c.texteBrut)
            }
        }
    }

    private func texte(_ c: ConstatCoach, jusqu n: Int) -> some View {
        Text(CarteCoach.attribue(c, jusqu: n))
            .font(.system(size: 16, weight: .bold, design: .rounded))
            .foregroundStyle(Theme.encre)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func ligne(_ c: ConstatCoach, depuisFeuille: Bool = false) -> some View {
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
                if let a = c.action { bouton(a, petit: true, depuisFeuille: depuisFeuille) }
            }
        }
    }

    private func bouton(_ a: ActionCoach, petit: Bool, depuisFeuille: Bool = false) -> some View {
        Button {
            if depuisFeuille {
                ouverte = false
                Task {
                    try? await Task.sleep(for: .milliseconds(450))
                    agir(a)
                }
            } else {
                agir(a)
            }
        } label: {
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
