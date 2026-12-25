import SwiftUI
import AskesisCoeur

/// La carte « Coach du jour » de l'écran Repas, basse exprès : le constat principal en bref s'écrit mot à mot, comme une réponse
/// qu'on tape (sauf mouvement réduit, ou si c'est déjà le texte montré), avec son action quand l'écran ne l'a pas déjà. Toucher le
/// message ouvre l'analyse complète (les textes entiers et leurs actions) dans un volet qui monte du bas, la carte ne bouge pas.
struct CarteCoach: View {
    let constats: [ConstatCoach]
    /// Le dernier message écrit à l'écran : le même ne se réécrit pas à chaque retour sur Repas.
    @Binding var dejaEcrit: String
    let agir: (ActionCoach) -> Void
    /// Ouvre la conversation avec Hector (`nil` : pas de bouton).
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
        let dit = constats.first?.enBref.texte
        _mots = State(initialValue: dejaEcrit.wrappedValue == dit ? .max : 0)
        _penseEncore = State(initialValue: dejaEcrit.wrappedValue != dit)
    }

    private var principal: ConstatCoach? { constats.first }
    private var autres: [ConstatCoach] { Array(constats.dropFirst().prefix(6)) }

    var body: some View {
        if let principal {
            let bref = principal.enBref
            // Hector parle : c'est lui, le coach du jour.
            let raccourci = principal.action.flatMap { action in action.raccourci.map { (action: action, mot: $0) } }
            CarteHector(discuter: discuter) {
                Button { ouverte = true } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            // Le nombre de conseils laisse sa place au bouton quand la ligne est trop courte.
                            ViewThatFits(in: .horizontal) {
                                enTete(principal, conseils: true)
                                enTete(principal, conseils: false)
                            }
                            if let raccourci {
                                Spacer(minLength: 0)
                                motDuBouton(raccourci.mot).hidden()
                            }
                        }
                        .frame(minHeight: 25)
                        messagePrincipal(bref)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Hector, ton coach du jour : " + bref.texteBrut)
                .accessibilityHint("Ouvre son analyse complète")
                .overlay(alignment: .topTrailing) {
                    if let raccourci { bouton(raccourci.action, mot: raccourci.mot) { agir(raccourci.action) } }
                }
                // Le message change à chaque verre d'eau, à chaque aliment : la carte garde sa hauteur, sinon les boutons du
                // dessous bougent sous le doigt et on en touche un autre.
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { hauteur = max(hauteur, $0) }
                .frame(minHeight: hauteur)
            }
            .task(id: bref.texte) { await ecrire(bref) }
            .onAppear { if demonstration == "coach" { ouverte = true } }
            .sheet(isPresented: $ouverte) { feuilleAnalyse(principal) }
        }
    }

    /// « Hector », et combien de conseils l'analyse complète contient.
    private func enTete(_ principal: ConstatCoach, conseils: Bool) -> some View {
        HStack(spacing: 8) {
            Text("Hector")
                .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.encre)
            if conseils && (!autres.isEmpty || principal.court != nil) {
                HStack(spacing: 3) {
                    Text(autres.isEmpty ? "Tout lire" : "\(autres.count + 1) conseils")
                        .font(.system(size: 12.5, weight: .semibold))
                    Image(systemName: "chevron.up")
                        .font(.system(size: 9.5, weight: .bold))
                }
                .foregroundStyle(Theme.accentSurSable)
            }
        }
        .lineLimit(1)
    }

    /// Le volet de l'analyse complète : le conseil principal, puis les autres, un trait entre chacun. Une action ferme le
    /// volet d'abord (elle peut ouvrir une autre fenêtre).
    private func feuilleAnalyse(_ principal: ConstatCoach) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .center, spacing: 12) {
                        Olive(humeur: .contente, taille: 62)
                        Text("Ce que je vois aujourd'hui")
                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                            .foregroundStyle(Theme.encre)
                    }
                    .padding(.bottom, 14)
                    ForEach(Array(([principal] + autres).enumerated()), id: \.element.id) { i, c in
                        if i > 0 { trait }
                        ligne(c).padding(.vertical, 13)
                    }
                }
                .padding(18)
                .tuilePastel(.hector, rayon: 26)
                .padding(16)
            }
            .background(Theme.fond)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { ouverte = false }.foregroundStyle(Theme.accent)
                }
            }
            .navigationTitle("L'analyse d'Hector")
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
            texte(c, jusqu: .max).opacity(0)
            if penseEncore {
                Text("• • •")
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundStyle(Theme.gris)
            } else {
                texte(c, jusqu: mots)
            }
        }
        // Deux lignes, même pour un message court : le suivant ne pousse pas le reste de l'écran.
        .frame(minHeight: 35, alignment: .topLeading)
    }

    /// Un message un peu long s'écrit un peu plus petit : il tient sur les mêmes deux lignes, et la carte garde sa hauteur.
    private func texte(_ c: ConstatCoach, jusqu n: Int) -> some View {
        let lettres = c.texteBrut.count
        return Text(CarteCoach.attribue(c, jusqu: n))
            .font(.system(size: lettres <= 60 ? 14.5 : lettres <= 72 ? 13.5 : 12.5, weight: .semibold, design: .rounded))
            .foregroundStyle(Theme.encre)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func ligne(_ c: ConstatCoach) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: CarteCoach.symbole(c.icone))
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.encre)
                .frame(width: 24, height: 24)
                .background(Theme.encre.opacity(0.09), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(CarteCoach.attribue(c, jusqu: .max))
                    .font(.system(size: 14))
                    .fixedSize(horizontal: false, vertical: true)
                if let a = c.action {
                    bouton(a) {
                        ouverte = false
                        Task {
                            try? await Task.sleep(for: .milliseconds(450))
                            agir(a)
                        }
                    }
                }
            }
        }
    }

    private func bouton(_ a: ActionCoach, mot: String? = nil, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            motDuBouton(mot ?? a.libelle).toucherLarge(8, cotes: 4)
        }
        .buttonStyle(.plain)
    }

    private func motDuBouton(_ mot: String) -> some View {
        Text(mot)
            .font(.system(size: 12.5, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Theme.carte.opacity(0.7), in: Capsule())
            .foregroundStyle(Theme.accentSurSable)
            .fixedSize()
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
