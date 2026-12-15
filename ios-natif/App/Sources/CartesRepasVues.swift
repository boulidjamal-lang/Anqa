import SwiftUI
import UIKit
import AskesisCoeur

/// Les pas et l'eau de l'écran Repas, côte à côte : la chaussure qui verdit vers les 7 500 pas et la gourde qui se remplit,
/// chacune avec + au-dessus de −. Une touche fait 500 pas ou 250 ml ; tenu, le bouton continue de plus en plus vite, et le
/// total ne s'écrit qu'au lâcher. Toucher un dessin ouvre la saisie exacte. (Le poids se note et se suit dans Progrès › Corps.)
struct CarteEauPas: View {
    let modele: ModeleRepas
    let saisir: (SaisieRapide.Mode) -> Void

    var body: some View {
        HStack(spacing: 10) {
            TuilePas(modele: modele) { saisir(.pas) }
            TuileEau(modele: modele) { saisir(.eau) }
        }
    }
}

/// Le fond commun des deux tuiles, et la quantité en cours (« +1 500 pas ») posée en haut à gauche pendant un appui.
private struct FondTuile: ViewModifier {
    let etiquette: String?
    /// Le pastel d'Olive de la tuile : menthe pour les pas, ciel pour l'eau.
    let pastel: Pastel

    func body(content: Content) -> some View {
        content
            .padding(.vertical, 12)
            .padding(.leading, 8)
            .padding(.trailing, 10)
            .frame(maxWidth: .infinity)
            .tuilePastel(pastel, rayon: 24)
            .overlay(alignment: .topLeading) {
                if let etiquette {
                    Text(etiquette)
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Theme.carte, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.1), lineWidth: 1))
                        .shadow(color: .black.opacity(0.15), radius: 4, y: 1)
                        .padding(8)
                        .transition(.opacity)
                        .accessibilityHidden(true)
                }
            }
            .animation(.easeOut(duration: 0.25), value: etiquette == nil)
    }
}

/// « +1 500 pas », « −250 ml », « +1,5 L ».
private func texteAttente(_ x: Double, pas: Bool) -> String {
    let signe = x < 0 ? "−" : "+", v = abs(x)
    if pas { return signe + JSONValeur.nombreFr(v, decimales: 0) + "\u{a0}pas" }
    return signe + (v >= 1000 ? Repas.texteLitres(v) + "\u{a0}L" : JSONValeur.nombreFr(v, decimales: 0) + "\u{a0}ml")
}

// MARK: Les pas

/// La chaussure : le vert monte du talon vers la pointe et fonce à mesure qu'on approche des 7 500 pas (le repère santé).
struct TuilePas: View {
    let modele: ModeleRepas
    /// Ouvre la saisie exacte des pas.
    let ouvrir: () -> Void
    @State private var attente = 0.0
    @State private var etiquette: String?
    @State private var tics = 0
    @State private var bravo = 0
    @State private var rebond = false
    /// Les 7 500 pas franchis : Olive passe sa couronne de laurier au-dessus de la chaussure, quelques secondes.
    @State private var couronne = false

    private static let repere = 7500.0
    private var pas: Double { max(0, modele.pas.nombre + attente) }
    private var atteint: Bool { pas >= Self.repere }

    var body: some View {
        HStack(spacing: 6) {
            Button(action: ouvrir) {
                VStack(spacing: 5) {
                    VueChaussure(part: min(1, pas / Self.repere))
                        .frame(height: 82)
                        .scaleEffect(rebond ? 1.12 : 1)
                        .overlay {
                            if couronne {
                                Olive(humeur: .joyeuse, accessoire: .couronne, salue: true, taille: 70)
                                    .transition(.scale(scale: 0.3).combined(with: .opacity))
                                    .accessibilityHidden(true)
                            }
                        }
                    Text(atteint ? JSONValeur.nombreFr(pas, decimales: 0) + "\u{a0}pas ✓" : JSONValeur.nombreFr(pas, decimales: 0) + " / 7\u{a0}500")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Pastel.menthe.texte)
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Pas du jour : \(JSONValeur.nombreFr(pas, decimales: 0)) sur 7\u{a0}500")
            .accessibilityHint("Touche pour noter tes pas")
            VStack(spacing: 8) {
                BoutonRepete(symbole: "plus", libelle: "Ajouter 500 pas", actif: pas < 100_000, tic: { avancer(500) }, valider: valider, annuler: annuler)
                BoutonRepete(symbole: "minus", libelle: "Retirer 500 pas", actif: pas > 0, tic: { avancer(-500) }, valider: valider, annuler: annuler)
            }
        }
        .modifier(FondTuile(etiquette: etiquette, pastel: .menthe))
        .sensoryFeedback(.selection, trigger: tics)
        .sensoryFeedback(.success, trigger: bravo)
        // Un autre jour : ce qui était en cours d'appui ne le suit pas.
        .onChange(of: modele.jour) { _, _ in attente = 0; etiquette = nil }
    }

    private func avancer(_ d: Double) {
        let base = modele.pas.nombre, avant = base + attente
        let apres = min(100_000, max(0, avant + d))
        guard apres != avant else { return }
        withAnimation(.snappy) { attente = apres - base }
        tics += 1
        etiquette = texteAttente(attente, pas: true)
    }

    private func valider() {
        guard attente != 0 else { return }
        let avant = modele.pas.nombre
        modele.ajouterPas(attente)
        attente = 0
        if avant < Self.repere && modele.pas.nombre >= Self.repere {
            bravo += 1
            withAnimation(.spring(response: 0.22, dampingFraction: 0.5)) { rebond = true }
            Task {
                try? await Task.sleep(for: .milliseconds(220))
                withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { rebond = false; couronne = true }
                try? await Task.sleep(for: .seconds(2.6))
                withAnimation(.easeOut(duration: 0.3)) { couronne = false }
            }
        }
        effacerEtiquette()
    }

    private func annuler() {
        withAnimation(.snappy) { attente = 0 }
        etiquette = nil
    }

    private func effacerEtiquette() {
        let affichee = etiquette
        Task {
            try? await Task.sleep(for: .milliseconds(1400))
            if etiquette == affichee { etiquette = nil }
        }
    }
}

/// La chaussure vue de dessus, au trait (repère 60 × 112) : la semelle, l'empeigne, le bout, les lacets et le col sombre.
struct VueChaussure: View {
    /// La part du repère atteinte, de 0 à 1.
    let part: Double

    var body: some View {
        GeometryReader { g in
            let k = g.size.height / 112
            ZStack {
                // Le vert, coupé à la forme de la semelle : il part du talon (y 109) et monte vers la pointe (y 3).
                Rectangle()
                    .fill(Theme.pas.opacity(0.28 + 0.72 * part))
                    .frame(height: 106 * k * part)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 3 * k)
                    .clipShape(TraceChaussure(partie: .semelle))
                    .animation(.spring(response: 0.5, dampingFraction: 0.85), value: part)
                TraceChaussure(partie: .col).fill(Theme.interieurChaussure)
                TraceChaussure(partie: .semelle).stroke(Color.primary.opacity(0.88), style: StrokeStyle(lineWidth: 2.4 * k, lineJoin: .round))
                TraceChaussure(partie: .details).stroke(Color.primary.opacity(0.88), style: StrokeStyle(lineWidth: 1.8 * k, lineCap: .round, lineJoin: .round))
                TraceChaussure(partie: .col).stroke(Color.primary.opacity(0.88), style: StrokeStyle(lineWidth: 2.2 * k, lineJoin: .round))
            }
        }
        .aspectRatio(60.0 / 112.0, contentMode: .fit)
        .shadow(color: Theme.pas.opacity(part >= 1 ? 0.45 : 0), radius: 8)
        .accessibilityHidden(true)
    }
}

/// Un tracé de la chaussure, dessiné dans son repère 60 × 112 puis mis à la taille de la vue.
private struct TraceChaussure: Shape {
    enum Partie { case semelle, details, col }
    let partie: Partie

    func path(in rect: CGRect) -> Path {
        var p = Path()
        switch partie {
        case .semelle: Self.semelle(&p)
        case .details: Self.details(&p)
        case .col: Self.col(&p)
        }
        return p.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: rect.width / 60, y: rect.height / 112))
    }

    private static func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    private static func semelle(_ p: inout Path) {
        p.move(to: pt(30, 3))
        p.addCurve(to: pt(56, 38), control1: pt(46, 3), control2: pt(56, 17))
        p.addCurve(to: pt(52, 73), control1: pt(56, 52), control2: pt(52, 60))
        p.addCurve(to: pt(30, 109), control1: pt(52, 91), control2: pt(46, 109))
        p.addCurve(to: pt(8, 73), control1: pt(14, 109), control2: pt(8, 91))
        p.addCurve(to: pt(4, 38), control1: pt(8, 60), control2: pt(4, 52))
        p.addCurve(to: pt(30, 3), control1: pt(4, 17), control2: pt(14, 3))
        p.closeSubpath()
    }

    private static func details(_ p: inout Path) {
        // L'empeigne, un peu en retrait du bord.
        p.move(to: pt(30, 8))
        p.addCurve(to: pt(51, 38), control1: pt(43, 8), control2: pt(51, 20))
        p.addCurve(to: pt(47, 73), control1: pt(51, 51), control2: pt(47, 60))
        p.addCurve(to: pt(30, 104), control1: pt(47, 88), control2: pt(42, 104))
        p.addCurve(to: pt(13, 73), control1: pt(18, 104), control2: pt(13, 88))
        p.addCurve(to: pt(9, 38), control1: pt(13, 60), control2: pt(9, 51))
        p.addCurve(to: pt(30, 8), control1: pt(9, 20), control2: pt(17, 8))
        p.closeSubpath()
        // Le bout renforcé.
        p.move(to: pt(15, 31))
        p.addCurve(to: pt(45, 31), control1: pt(17, 18), control2: pt(43, 18))
        // La languette et les lacets croisés.
        p.addRoundedRect(in: CGRect(x: 19, y: 34, width: 22, height: 40), cornerSize: CGSize(width: 8, height: 8))
        for y in [41.0, 50, 59] {
            p.move(to: pt(20, y)); p.addLine(to: pt(40, y + 5))
            p.move(to: pt(40, y)); p.addLine(to: pt(20, y + 5))
        }
    }

    private static func col(_ p: inout Path) {
        p.move(to: pt(19, 80))
        p.addCurve(to: pt(30, 70), control1: pt(19, 72), control2: pt(24, 70))
        p.addCurve(to: pt(41, 80), control1: pt(36, 70), control2: pt(41, 72))
        p.addCurve(to: pt(30, 99), control1: pt(41, 92), control2: pt(37, 99))
        p.addCurve(to: pt(19, 80), control1: pt(23, 99), control2: pt(19, 92))
        p.closeSubpath()
    }
}

// MARK: L'eau

/// La gourde (`VueGourde`, son eau qui ondule et penche avec le téléphone) : chaque pas de l'appui la remplit ou la vide aussitôt,
/// le filet coule tant qu'on tient + ; le total s'écrit au lâcher.
struct TuileEau: View {
    let modele: ModeleRepas
    /// Ouvre la saisie d'une autre quantité.
    let ouvrir: () -> Void
    @State private var moteur = MoteurGourde()
    @State private var capteurs = CapteursGourde()
    @State private var attente = 0.0
    @State private var etiquette: String?
    @State private var tics = 0
    @State private var bravo = 0
    @Environment(\.scenePhase) private var phase

    private var bu: Double { max(0, modele.eau.bu + attente) }
    private var atteint: Bool { modele.eau.besoin > 0 && bu >= modele.eau.besoin }

    var body: some View {
        HStack(spacing: 6) {
            Button(action: ouvrir) {
                VStack(spacing: 5) {
                    // La toile garde de la place au-dessus du bouchon pour le filet d'eau, et un peu dessous pour l'ombre :
                    // elle mord sur les marges.
                    VueGourde(moteur: moteur)
                        .frame(height: 112)
                        .padding(.top, -23)
                        .padding(.bottom, -7)
                    Text(Repas.texteLitres(bu) + " / " + modele.eau.litresBesoin + "\u{a0}L" + (atteint ? " ✓" : ""))
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Pastel.ciel.texte)
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Eau bue : \(Repas.texteLitres(bu)) litre sur \(modele.eau.litresBesoin)\(atteint ? ", besoin du jour couvert" : "")")
            .accessibilityHint("Touche pour une autre quantité")
            VStack(spacing: 8) {
                BoutonRepete(symbole: "plus", libelle: "Ajouter 250 ml", actif: bu < 10_000, tic: { avancer(250) }, valider: valider, annuler: annuler)
                BoutonRepete(symbole: "minus", libelle: "Retirer 250 ml", actif: bu > 0, tic: { avancer(-250) }, valider: valider, annuler: annuler)
            }
        }
        .modifier(FondTuile(etiquette: etiquette, pastel: .ciel))
        .sensoryFeedback(.selection, trigger: tics)
        .sensoryFeedback(.success, trigger: bravo)
        .onAppear {
            moteur.atteint = modele.eau.atteint
            moteur.niveau(MoteurGourde.partGourde(modele.eau.bu, modele.eau.besoin), immediat: true)
            capteurs.demarrer(moteur)
        }
        .onDisappear { capteurs.arreter() }
        .onChange(of: phase) { _, nouvelle in
            if nouvelle == .active { capteurs.demarrer(moteur) } else { capteurs.arreter() }
        }
        // Une saisie ailleurs : le niveau suit (hors appui et versement, qui s'en chargent eux-mêmes).
        .onChange(of: modele.eau) { _, eau in
            if moteur.anim == nil && attente == 0 {
                moteur.atteint = eau.atteint
                moteur.niveau(MoteurGourde.partGourde(eau.bu, eau.besoin), immediat: false)
            }
        }
        .onChange(of: modele.jour) { _, _ in
            attente = 0
            etiquette = nil
            moteur.arreter()
            moteur.atteint = modele.eau.atteint
            moteur.niveau(MoteurGourde.partGourde(modele.eau.bu, modele.eau.besoin), immediat: true)
        }
    }

    private var maintenant: Double { Date.timeIntervalSinceReferenceDate * 1000 }

    private func avancer(_ d: Double) {
        let base = modele.eau.bu, avant = base + attente
        let apres = min(10_000, max(0, avant + d))
        guard apres != avant else { return }
        attente = apres - base
        tics += 1
        etiquette = texteAttente(attente, pas: false)
        moteur.verser(avantMl: avant, apresMl: apres, quota: modele.eau.besoin, now: maintenant)
    }

    private func valider() {
        guard attente != 0 else { return }
        let avant = modele.eau.bu
        modele.ajouterEau(attente)
        attente = 0
        if modele.eau.besoin > 0 && avant < modele.eau.besoin && modele.eau.atteint { bravo += 1 }
        effacerEtiquette()
    }

    /// Le doigt est parti faire défiler l'écran : rien n'est noté, la gourde revient où elle était.
    private func annuler() {
        guard attente != 0 else { return }
        let avant = modele.eau.bu + attente
        attente = 0
        etiquette = nil
        moteur.verser(avantMl: avant, apresMl: modele.eau.bu, quota: modele.eau.besoin, now: maintenant)
    }

    private func effacerEtiquette() {
        let affichee = etiquette
        Task {
            try? await Task.sleep(for: .milliseconds(1400))
            if etiquette == affichee { etiquette = nil }
        }
    }
}

// MARK: Le bouton qui se répète

/// Un bouton rond + ou −, cerclé au trait comme la chaussure (sans couleur : la couleur reste au dessin) : une touche fait un
/// pas ; tenu, il en refait, de plus en plus vite (`tic`). Au lâcher, `valider` enregistre le total une seule fois ; si le
/// doigt part faire défiler l'écran (l'appui est annulé sans être lâché sur le bouton), `annuler` l'oublie. VoiceOver et le
/// clavier font une touche.
struct BoutonRepete: View {
    let symbole: String
    let libelle: String
    let actif: Bool
    let tic: () -> Void
    let valider: () -> Void
    let annuler: () -> Void
    @State private var boucle: Task<Void, Never>?
    @State private var presse = false
    @State private var valide = false

    var body: some View {
        Button {
            boucle?.cancel()
            boucle = nil
            if !presse { tic() }
            presse = false
            valide = true
            valider()
        } label: {
            Image(systemName: symbole)
                .font(.system(size: 17, weight: .bold))
                .frame(width: 44, height: 44)
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.85), lineWidth: 1.8))
                .foregroundStyle(Color.primary)
                .contentShape(Circle())
        }
        .buttonStyle(StyleRepete { oui in
            if oui {
                presse = true
                valide = false
                tic()
                boucle?.cancel()
                boucle = Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(420))
                    var n = 0
                    while !Task.isCancelled {
                        tic()
                        n += 1
                        try? await Task.sleep(for: .milliseconds(n < 4 ? 240 : n < 10 ? 140 : 70))
                    }
                }
            } else {
                boucle?.cancel()
                boucle = nil
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(300))
                    if presse && !valide {
                        presse = false
                        annuler()
                    }
                }
            }
        })
        // Pas de désactivation pendant l'appui : elle l'annulerait (et le total serait perdu).
        .disabled(!actif && !presse)
        .opacity(actif || presse ? 1 : 0.3)
        .accessibilityLabel(libelle)
        .accessibilityHint("Garde le doigt appuyé pour aller plus vite")
    }
}

/// Le style du bouton qui se répète : il rétrécit sous le doigt et dit quand l'appui commence et finit.
private struct StyleRepete: ButtonStyle {
    let appui: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, oui in appui(oui) }
    }
}
