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
                        .foregroundStyle(Theme.encre)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Theme.carte, in: Capsule())
                        .overlay(Capsule().strokeBorder(Theme.encre.opacity(0.1), lineWidth: 1))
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
    /// Les 7 500 pas franchis : Hector passe avec sa couronne d'olivier à la place de la chaussure, quelques secondes.
    @State private var couronne = false

    private static let repere = 7500.0
    private var pas: Double { max(0, modele.pas.nombre + attente) }
    private var atteint: Bool { pas >= Self.repere }

    var body: some View {
        HStack(spacing: 6) {
            Button(action: ouvrir) {
                VStack(spacing: 5) {
                    VueChaussure(part: min(1, pas / Self.repere))
                        .frame(height: 86)
                        .scaleEffect(rebond ? 1.12 : 1)
                        // Hector prend sa place : elle dépassait de chaque côté du casque.
                        .opacity(couronne ? 0 : 1)
                        .overlay {
                            if couronne {
                                Olive(humeur: .joyeuse, pose: .couronne, salue: true, taille: 84)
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

/// La chaussure vue de dessus, en autocollant (repère 60 × 112) : un aplat blanc cerné d'encre, le bout, trois lacets et le col
/// sombre, posés sur une ombre menthe. Le vert monte du talon vers la pointe en vague, et fonce à mesure qu'on approche du repère.
/// Le dessin est le même en clair et en sombre, comme un autocollant.
struct VueChaussure: View {
    /// La part du repère atteinte, de 0 à 1.
    let part: Double

    /// Le trait et le col : l'encre d'Olive, fixe (l'autocollant ne change pas avec le thème).
    private static let trait = Color(uiColor: UIColor(hexa: 0x2B2340))
    private static let col = Color(uiColor: UIColor(hexa: 0x2B2F36))

    var body: some View {
        GeometryReader { g in
            let k = g.size.height / 112
            ZStack {
                TraceChaussure(partie: .semelle).fill(Pastel.menthe.ombre).offset(y: 3 * k)
                TraceChaussure(partie: .semelle).fill(Color.white)
                VagueChaussure(part: part)
                    .fill(Theme.pas.opacity(0.35 + 0.65 * part))
                    .clipShape(TraceChaussure(partie: .semelle))
                    .opacity(part > 0 ? 1 : 0)
                    .animation(.spring(response: 0.5, dampingFraction: 0.85), value: part)
                TraceChaussure(partie: .semelle).stroke(Self.trait, style: StrokeStyle(lineWidth: 3 * k, lineJoin: .round))
                TraceChaussure(partie: .bout).stroke(Self.trait, style: StrokeStyle(lineWidth: 2.4 * k, lineCap: .round))
                TraceChaussure(partie: .lacets).stroke(Self.trait, style: StrokeStyle(lineWidth: 3 * k, lineCap: .round))
                TraceChaussure(partie: .col).fill(Self.col)
                TraceChaussure(partie: .col).stroke(Self.trait, style: StrokeStyle(lineWidth: 2.4 * k))
            }
        }
        .aspectRatio(60.0 / 112.0, contentMode: .fit)
        .shadow(color: Theme.pas.opacity(part >= 1 ? 0.45 : 0), radius: 8)
        .accessibilityHidden(true)
    }
}

/// Le vert de la chaussure : plein du talon jusqu'à une vague, qui monte avec la part (au repère, toute la chaussure).
private struct VagueChaussure: Shape {
    var part: Double
    var animatableData: Double {
        get { part }
        set { part = newValue }
    }

    func path(in rect: CGRect) -> Path {
        // La crête : au talon (y 109) à 0, au-dessus de la pointe (y −7) au repère.
        let h = 109 - 116 * min(max(part, 0), 1)
        var p = Path()
        p.move(to: CGPoint(x: -5, y: h))
        var x = -5.0, haut = true
        while x < 75 {
            p.addQuadCurve(to: CGPoint(x: x + 20, y: h), control: CGPoint(x: x + 10, y: haut ? h - 5 : h + 5))
            x += 20
            haut.toggle()
        }
        p.addLine(to: CGPoint(x: 75, y: 125))
        p.addLine(to: CGPoint(x: -5, y: 125))
        p.closeSubpath()
        return p.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: rect.width / 60, y: rect.height / 112))
    }
}

/// Un tracé de la chaussure, dessiné dans son repère 60 × 112 puis mis à la taille de la vue.
private struct TraceChaussure: Shape {
    enum Partie { case semelle, bout, lacets, col }
    let partie: Partie

    func path(in rect: CGRect) -> Path {
        var p = Path()
        switch partie {
        case .semelle: Self.semelle(&p)
        case .bout:
            p.move(to: pt(16, 30))
            p.addCurve(to: pt(44, 30), control1: pt(19, 18), control2: pt(41, 18))
        case .lacets:
            for y in [42.0, 50, 58] {
                p.move(to: pt(22, y))
                p.addLine(to: pt(38, y))
            }
        case .col:
            p.addEllipse(in: CGRect(x: 20, y: 73, width: 20, height: 26))
        }
        return p.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: rect.width / 60, y: rect.height / 112))
    }

    private func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    private static func semelle(_ p: inout Path) {
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        p.move(to: pt(30, 3))
        p.addCurve(to: pt(56, 38), control1: pt(46, 3), control2: pt(56, 17))
        p.addCurve(to: pt(52, 73), control1: pt(56, 52), control2: pt(52, 60))
        p.addCurve(to: pt(30, 109), control1: pt(52, 91), control2: pt(46, 109))
        p.addCurve(to: pt(8, 73), control1: pt(14, 109), control2: pt(8, 91))
        p.addCurve(to: pt(4, 38), control1: pt(8, 60), control2: pt(4, 52))
        p.addCurve(to: pt(30, 3), control1: pt(4, 17), control2: pt(14, 3))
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
                    VueGourde(moteur: moteur, part: VersementEau.part(bu, modele.eau.besoin), atteint: atteint)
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
            moteur.niveau(VersementEau.part(modele.eau.bu, modele.eau.besoin), immediat: true)
            capteurs.demarrer(moteur)
        }
        .onDisappear { capteurs.arreter() }
        .onChange(of: phase) { _, nouvelle in
            if nouvelle == .active { capteurs.demarrer(moteur) } else { capteurs.arreter() }
        }
        // Une saisie ailleurs : le niveau suit (hors appui, qui s'en charge lui-même).
        .onChange(of: modele.eau) { _, eau in
            if attente == 0 { moteur.suivre(ml: eau.bu, quota: eau.besoin, atteint: eau.atteint, now: maintenant) }
        }
        .onChange(of: modele.jour) { _, _ in
            attente = 0
            etiquette = nil
            moteur.arreter()
            moteur.atteint = modele.eau.atteint
            moteur.niveau(VersementEau.part(modele.eau.bu, modele.eau.besoin), immediat: true)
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

    /// Le doigt est parti faire défiler l'écran : rien n'est noté, la gourde revient où elle était (sans rien verser : un − oublié
    /// n'est pas de l'eau bue).
    private func annuler() {
        guard attente != 0 else { return }
        attente = 0
        etiquette = nil
        moteur.suivre(ml: modele.eau.bu, quota: modele.eau.besoin, atteint: modele.eau.atteint, now: maintenant)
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
    /// La touche a été plus rapide que l'annonce de l'appui : elle est déjà comptée, l'annonce qui suit n'en refait pas une
    /// (le total montait d'un pas de trop, puis revenait).
    @State private var devance = false
    /// Le numéro de l'appui : la vérification d'un appui fini ne touche pas au suivant (deux touches rapides).
    @State private var numero = 0

    var body: some View {
        Button {
            boucle?.cancel()
            boucle = nil
            if !presse {
                tic()
                devance = true
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(250))
                    devance = false
                }
            }
            presse = false
            valide = true
            valider()
        } label: {
            Image(systemName: symbole)
                .font(.system(size: 17, weight: .bold))
                .frame(width: 44, height: 44)
                .overlay(Circle().strokeBorder(Theme.encre.opacity(0.85), lineWidth: 1.8))
                .foregroundStyle(Theme.encre)
                .contentShape(Circle())
        }
        .buttonStyle(StyleRepete { oui in
            if oui {
                if devance {
                    devance = false
                    return
                }
                presse = true
                valide = false
                numero += 1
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
                let appui = numero
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(300))
                    if appui == numero && presse && !valide {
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
