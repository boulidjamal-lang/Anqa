import SwiftUI
import UIKit

// Le style « Olive » : la mascotte, le gros bouton corail en relief, les cartes à ombre pleine, la barre d'onglets
// Jour · Séance · + · Progrès, et le fond crème de toutes les listes.

/// Olive, la mascotte : une olive verte avec sa feuille, qui cligne des yeux et respire doucement.
/// Dessinée dans un repère de 124 × 128 points (celui des maquettes), à la hauteur demandée.
struct Olive: View {
    enum Humeur { case contente, joyeuse, concentree }
    enum Accessoire { case aucun, bandeau, haltere, couronne }

    var humeur: Humeur = .contente
    var accessoire: Accessoire = .aucun
    /// Le bras droit levé (un salut, un encouragement).
    var salue = false
    var taille: CGFloat = 80
    /// Immobile (les petites vignettes, les listes) : ni clignement, ni respiration.
    var immobile = false

    @Environment(\.accessibilityReduceMotion) private var reduireMouvements
    @Environment(\.colorScheme) private var schema
    @State private var yeuxFermes = false
    @State private var inspire = false

    private static let corps = Color(uiColor: UIColor(hexa: 0x9BC46A))
    private static let reflet = Color(uiColor: UIColor(hexa: 0xB9DA8A))
    private static let feuille = Color(uiColor: UIColor(hexa: 0x5FA05A))
    private static let bras = Color(uiColor: UIColor(hexa: 0x86B356))
    private static let encre = Color(uiColor: UIColor(hexa: 0x2B2340))
    private static let joues = Color(uiColor: UIColor(hexa: 0xFF9C8A))
    private static let laurier = Color(uiColor: UIColor(hexa: 0x4E8B47))

    var body: some View {
        Canvas { ctx, taille in
            let echelle = taille.height / 128
            ctx.scaleBy(x: echelle, y: echelle)
            // Le repère des maquettes commence 6 points plus à gauche (le bras gauche dépasse un peu).
            ctx.translateBy(x: 6, y: 0)
            dessiner(&ctx)
        }
        .frame(width: taille * 124 / 128, height: taille)
        .scaleEffect(x: 1, y: inspire ? 1.025 : 1, anchor: .bottom)
        .accessibilityHidden(true)
        .task(id: immobile || reduireMouvements) {
            guard !immobile, !reduireMouvements else { return }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { inspire = true }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Double.random(in: 2.8...5.2)))
                if Task.isCancelled { break }
                yeuxFermes = true
                try? await Task.sleep(for: .milliseconds(130))
                yeuxFermes = false
            }
        }
    }

    private func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
    }

    private func dessiner(_ ctx: inout GraphicsContext) {
        let trait = StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round)
        // L'ombre au sol.
        ctx.fill(ellipse(56, 122, 34, 5), with: .color(schema == .dark ? .black.opacity(0.45) : Color(uiColor: UIColor(hexa: 0xE8D9C8))))
        // Le bras droit : levé pour saluer, ou tenant l'haltère au-dessus de la tête.
        if salue || accessoire == .haltere {
            var b = Path()
            b.move(to: CGPoint(x: 94, y: 76))
            b.addCurve(to: CGPoint(x: 100, y: 42), control1: CGPoint(x: 106, y: 66), control2: CGPoint(x: 108, y: 52))
            ctx.stroke(b, with: .color(Self.bras), style: StrokeStyle(lineWidth: 7, lineCap: .round))
        }
        if accessoire == .haltere {
            var g = Path()
            g.move(to: CGPoint(x: 18, y: 76))
            g.addCurve(to: CGPoint(x: 12, y: 42), control1: CGPoint(x: 6, y: 66), control2: CGPoint(x: 4, y: 52))
            ctx.stroke(g, with: .color(Self.bras), style: StrokeStyle(lineWidth: 7, lineCap: .round))
            ctx.fill(Path(roundedRect: CGRect(x: 6, y: 34, width: 100, height: 6), cornerRadius: 3), with: .color(Self.encre))
            for x in [0.0, 100.0] {
                ctx.fill(Path(roundedRect: CGRect(x: x - 2, y: 26, width: 10, height: 22), cornerRadius: 3), with: .color(Self.encre))
            }
        }
        // Le corps, son reflet et la feuille.
        ctx.fill(ellipse(56, 72, 40, 48), with: .color(Self.corps))
        var reflet = ctx
        reflet.translateBy(x: 44, y: 50)
        reflet.rotate(by: .degrees(-25))
        reflet.fill(ellipse(0, 0, 12, 8), with: .color(Self.reflet))
        var f = Path()
        f.move(to: CGPoint(x: 58, y: 24))
        f.addCurve(to: CGPoint(x: 96, y: 16), control1: CGPoint(x: 70, y: 10), control2: CGPoint(x: 88, y: 10))
        f.addCurve(to: CGPoint(x: 58, y: 26), control1: CGPoint(x: 86, y: 22), control2: CGPoint(x: 74, y: 28))
        f.closeSubpath()
        ctx.fill(f, with: .color(Self.feuille))
        // Le bandeau de sport.
        if accessoire == .bandeau {
            var t = Path()
            t.move(to: CGPoint(x: 19, y: 48))
            t.addQuadCurve(to: CGPoint(x: 93, y: 48), control: CGPoint(x: 56, y: 36))
            ctx.stroke(t, with: .color(Theme.corail), style: StrokeStyle(lineWidth: 8, lineCap: .round))
        }
        // La couronne de laurier.
        if accessoire == .couronne {
            let feuilles: [(CGFloat, CGFloat, Double)] = [(22, 34, -50), (28, 26, -35), (36, 20, -20), (46, 17, -5),
                                                          (90, 34, 50), (84, 26, 35), (76, 20, 20), (66, 17, 5)]
            for (x, y, angle) in feuilles {
                var l = ctx
                l.translateBy(x: x, y: y)
                l.rotate(by: .degrees(angle))
                l.fill(ellipse(0, 0, 6, 3.2), with: .color(Self.laurier))
            }
        }
        // Les yeux.
        if yeuxFermes || humeur == .joyeuse {
            for x in [CGFloat(42), 70] {
                var o = Path()
                if yeuxFermes && humeur != .joyeuse {
                    o.move(to: CGPoint(x: x - 6, y: 68))
                    o.addLine(to: CGPoint(x: x + 6, y: 68))
                } else {
                    o.move(to: CGPoint(x: x - 6, y: 68))
                    o.addQuadCurve(to: CGPoint(x: x + 6, y: 68), control: CGPoint(x: x, y: 62))
                }
                ctx.stroke(o, with: .color(Self.encre), style: trait)
            }
        } else {
            for x in [CGFloat(42), 70] {
                ctx.fill(ellipse(x, 68, 6.5, humeur == .concentree ? 5 : 6.5), with: .color(Self.encre))
                ctx.fill(ellipse(x + 2, 66, 2, 2), with: .color(.white))
            }
        }
        // Les joues.
        ctx.fill(ellipse(30, 84, 7, 4.5), with: .color(Self.joues))
        ctx.fill(ellipse(82, 84, 7, 4.5), with: .color(Self.joues))
        // La bouche.
        var b = Path()
        switch humeur {
        case .joyeuse:
            b.move(to: CGPoint(x: 44, y: 84))
            b.addQuadCurve(to: CGPoint(x: 68, y: 84), control: CGPoint(x: 56, y: 100))
            b.closeSubpath()
            ctx.fill(b, with: .color(Self.encre))
        case .contente:
            b.move(to: CGPoint(x: 46, y: 84))
            b.addQuadCurve(to: CGPoint(x: 66, y: 84), control: CGPoint(x: 56, y: 94))
            ctx.stroke(b, with: .color(Self.encre), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        case .concentree:
            b.move(to: CGPoint(x: 50, y: 88))
            b.addLine(to: CGPoint(x: 62, y: 88))
            ctx.stroke(b, with: .color(Self.encre), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        }
    }
}

/// Une bulle où Olive parle : la mascotte à gauche, son nom et son message à droite, sur une tuile pastel.
struct BulleOlive<Contenu: View>: View {
    var pastel: Pastel = .beurre
    var humeur: Olive.Humeur = .contente
    var accessoire: Olive.Accessoire = .aucun
    var taille: CGFloat = 74
    @ViewBuilder var contenu: Contenu

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Olive(humeur: humeur, accessoire: accessoire, salue: humeur == .joyeuse, taille: taille)
            VStack(alignment: .leading, spacing: 4) {
                Text("Olive").font(.system(size: 13, weight: .heavy, design: .rounded)).foregroundStyle(pastel.texte)
                contenu
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .tuilePastel(pastel, rayon: 26)
    }
}

/// Le gros bouton corail d'Olive : un relief qui s'enfonce quand on appuie.
struct BoutonOlive: ButtonStyle {
    var couleur: Color = Theme.corail
    var ombre: Color = Theme.corailOmbre
    var texte: Color = .white
    var hauteur: CGFloat = 58

    func makeBody(configuration: Configuration) -> some View {
        Corps(configuration: configuration, style: self)
    }

    private struct Corps: View {
        let configuration: ButtonStyleConfiguration
        let style: BoutonOlive
        @Environment(\.isEnabled) private var actif

        var body: some View {
            let presse = configuration.isPressed && actif
            let forme = RoundedRectangle(cornerRadius: 22, style: .continuous)
            configuration.label
                .font(.system(size: 19, weight: .heavy, design: .rounded))
                .foregroundStyle(style.texte)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity)
                .frame(height: style.hauteur)
                .background(style.couleur, in: forme)
                .offset(y: presse ? 4 : 0)
                .background(forme.fill(style.ombre).offset(y: 5))
                .opacity(actif ? 1 : 0.45)
                .contentShape(forme)
                .animation(.snappy(duration: 0.12), value: presse)
        }
    }
}

extension BoutonOlive {
    /// Le gros bouton blanc (l'action secondaire, sous le corail).
    static var blanc: BoutonOlive { BoutonOlive(couleur: Theme.carte, ombre: Theme.ombreCarte, texte: Theme.encre, hauteur: 52) }
}

extension View {
    /// Une carte d'Olive : fond blanc arrondi et ombre pleine en bas.
    func carteOlive(_ rayon: CGFloat = 24, fond: Color = Theme.carte, ombre: Color = Theme.ombreCarte) -> some View {
        let forme = RoundedRectangle(cornerRadius: rayon, style: .continuous)
        return self
            .background(fond, in: forme)
            .background(forme.fill(ombre).offset(y: 4))
    }

    /// Une tuile pastel (calories, protéines, eau, pas…) : son fond et son ombre de la même teinte.
    func tuilePastel(_ pastel: Pastel, rayon: CGFloat = 24) -> some View {
        carteOlive(rayon, fond: pastel.fond, ombre: pastel.ombre)
    }

    /// Le fond crème d'Olive derrière une liste ou un formulaire.
    func fondOlive() -> some View {
        self.scrollContentBackground(.hidden)
            .background { Theme.fond.ignoresSafeArea() }
    }
}

/// Les listes de l'app : celles de SwiftUI, posées sur le fond crème d'Olive (les lignes restent blanches), avec en bas la
/// place de la barre d'Olive quand elles sont dans un onglet.
/// Ce nom cache celui de SwiftUI dans ce module : chaque `List { … }` de l'app passe par ici.
struct List<Contenu: View>: View {
    @Environment(\.margeBarreOlive) private var marge
    private let contenu: Contenu

    init(@ViewBuilder content: () -> Contenu) {
        contenu = content()
    }

    var body: some View {
        SwiftUI.List { contenu }.fondOlive().margeBas(marge)
    }
}

/// Les formulaires de l'app, sur le même fond crème (même principe que `List`).
struct Form<Contenu: View>: View {
    @Environment(\.margeBarreOlive) private var marge
    private let contenu: Contenu

    init(@ViewBuilder content: () -> Contenu) {
        contenu = content()
    }

    var body: some View {
        SwiftUI.Form { contenu }.fondOlive().margeBas(marge)
    }
}

/// Les piles de navigation de l'app. Celle d'un onglet (posée sous `avecBarreOlive()`) donne à tout ce qu'elle montre, écrans
/// poussés compris, la marge de la barre d'Olive ; celle d'une feuille, aucune (la barre n'est pas par-dessus une feuille).
struct NavigationStack<Contenu: View>: View {
    @Environment(\.ongletSousBarreOlive) private var onglet
    @Environment(\.hauteurBandeaux) private var bandeaux
    private let chemin: Binding<[String]>?
    private let contenu: Contenu

    init(@ViewBuilder root: () -> Contenu) {
        chemin = nil
        contenu = root()
    }

    init(path: Binding<[String]>, @ViewBuilder root: () -> Contenu) {
        chemin = path
        contenu = root()
    }

    var body: some View {
        Group {
            if let chemin {
                SwiftUI.NavigationStack(path: chemin) { contenu }
            } else {
                SwiftUI.NavigationStack { contenu }
            }
        }
        .environment(\.margeBarreOlive, onglet ? BarreOnglets.hauteur + bandeaux : 0)
        .environment(\.ongletSousBarreOlive, false)
    }
}

private struct CleMargeBarreOlive: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

private struct CleOngletSousBarreOlive: EnvironmentKey {
    static let defaultValue = false
}

private struct CleHauteurBandeaux: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    /// La place à laisser sous la fin des listes : la hauteur de la barre d'Olive dans un onglet, 0 dans une feuille.
    var margeBarreOlive: CGFloat {
        get { self[CleMargeBarreOlive.self] }
        set { self[CleMargeBarreOlive.self] = newValue }
    }

    /// La hauteur des bandeaux posés au-dessus de la barre (invitation d'un gymbro, analyse prête) : les listes la laissent libre
    /// en bas, ils ne cachent donc rien.
    var hauteurBandeaux: CGFloat {
        get { self[CleHauteurBandeaux.self] }
        set { self[CleHauteurBandeaux.self] = newValue }
    }

    /// Posé par `avecBarreOlive()` : la prochaine `NavigationStack` est celle d'un onglet (elle le remet à faux pour la suite).
    var ongletSousBarreOlive: Bool {
        get { self[CleOngletSousBarreOlive.self] }
        set { self[CleOngletSousBarreOlive.self] = newValue }
    }
}

/// Ce qui est posé en bas d'un onglet (l'annulation d'une suppression) remonte au-dessus de la barre d'Olive.
private struct AuDessusDeLaBarreOlive: ViewModifier {
    @Environment(\.margeBarreOlive) private var marge

    func body(content: Content) -> some View {
        content.padding(.bottom, marge)
    }
}

extension View {
    func auDessusDeLaBarreOlive() -> some View { modifier(AuDessusDeLaBarreOlive()) }

    /// La marge du bas d'une liste qui défile, s'il y en a une : ajoutée à sa zone sûre, posée sur la liste elle-même (un
    /// `contentMargins` remplaçait la marge du bas de la liste au lieu de s'y ajouter).
    @ViewBuilder func margeBas(_ marge: CGFloat) -> some View {
        if marge > 0 {
            self.safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: marge).allowsHitTesting(false) }
        } else {
            self
        }
    }
}

/// Les sections des listes et formulaires : leur titre à l'encre d'Olive, en gras arrondi, au lieu du petit titre gris du
/// système (même principe que `List` : ce nom masque celui de SwiftUI dans toute l'app).
struct Section<Entete: View, Contenu: View, Pied: View>: View {
    private let entete: Entete
    private let contenu: Contenu
    private let pied: Pied

    init(@ViewBuilder content: () -> Contenu, @ViewBuilder header: () -> Entete, @ViewBuilder footer: () -> Pied) {
        contenu = content()
        entete = header()
        pied = footer()
    }

    var body: some View {
        if Entete.self == EmptyView.self {
            SwiftUI.Section { contenu } header: { entete } footer: { pied }
        } else {
            SwiftUI.Section {
                contenu
            } header: {
                entete
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.encre, Theme.gris)
                    .textCase(nil)
            } footer: {
                pied
            }
        }
    }
}

extension Section where Entete == EmptyView, Pied == EmptyView {
    init(@ViewBuilder content: () -> Contenu) {
        self.init(content: content, header: { EmptyView() }, footer: { EmptyView() })
    }
}

extension Section where Pied == EmptyView {
    init(@ViewBuilder content: () -> Contenu, @ViewBuilder header: () -> Entete) {
        self.init(content: content, header: header, footer: { EmptyView() })
    }
}

extension Section where Entete == EmptyView {
    init(@ViewBuilder content: () -> Contenu, @ViewBuilder footer: () -> Pied) {
        self.init(content: content, header: { EmptyView() }, footer: footer)
    }
}

extension Section where Entete == Text, Pied == EmptyView {
    init<Titre: StringProtocol>(_ titre: Titre, @ViewBuilder content: () -> Contenu) {
        self.init(content: content, header: { Text(titre) }, footer: { EmptyView() })
    }
}

/// La barre d'onglets d'Olive : Jour · Séance · + · Progrès (et Admin pour l'administrateur), posée en bas de l'écran, le + toujours au
/// milieu. Le profil n'a pas d'onglet : il s'ouvre par le rond en haut à droite (`RondProfil`).
struct BarreOnglets: View {
    /// La place à garder sous le contenu de chaque onglet pour que la barre ne cache rien.
    // La barre (62) et son pied (6), plus le + qui dépasse au-dessus (16) et un peu d'air : la fin d'une liste reste lisible.
    static let hauteur: CGFloat = 96

    @Binding var onglet: String
    var admin: Bool
    var ajouter: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 0) {
                element("repas", "Jour", "house.fill")
                element("seance", "Séance", "dumbbell.fill")
            }
            Button(action: ajouter) {
                Image(systemName: "plus")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: 58, height: 58)
                    .background(Theme.corail, in: Circle())
                    .background(Circle().fill(Theme.corailOmbre).offset(y: 4))
            }
            .buttonStyle(BoutonRond())
            .offset(y: -16)
            .frame(width: 74)
            .accessibilityLabel("Ajouter un repas")
            HStack(spacing: 0) {
                element("progres", "Progrès", "chart.line.uptrend.xyaxis")
                if admin { element("admin", "Admin", "crown.fill") }
            }
        }
        .frame(height: 62)
        .carteOlive(26)
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
        .sensoryFeedback(.selection, trigger: onglet)
    }

    private func element(_ id: String, _ titre: String, _ symbole: String) -> some View {
        let choisi = onglet == id
        return Button {
            onglet = id
        } label: {
            VStack(spacing: 3) {
                Image(systemName: symbole).font(.system(size: 19, weight: .bold))
                Text(titre).font(.system(size: 11, weight: choisi ? .heavy : .bold, design: .rounded))
            }
            .foregroundStyle(choisi ? Theme.accent : Theme.gris)
            .frame(maxWidth: .infinity)
            .frame(height: 62)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(choisi ? .isSelected : [])
    }

    /// Le + qui s'enfonce dans son ombre quand on appuie.
    private struct BoutonRond: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? 0.94 : 1)
                .animation(.snappy(duration: 0.12), value: configuration.isPressed)
        }
    }
}

/// Les barres de navigation en police arrondie, comme le reste d'Olive.
enum ApparenceOlive {
    static func installer() {
        func arrondie(_ taille: CGFloat, _ poids: UIFont.Weight) -> UIFont {
            let base = UIFont.systemFont(ofSize: taille, weight: poids)
            guard let descripteur = base.fontDescriptor.withDesign(.rounded) else { return base }
            return UIFont(descriptor: descripteur, size: taille)
        }
        func dynamique(_ clair: UInt32, _ sombre: UInt32) -> UIColor {
            UIColor { traits in UIColor(hexa: traits.userInterfaceStyle == .dark ? sombre : clair) }
        }
        let encre = dynamique(0x2B2340, 0xF4EFFA)
        let creme = dynamique(0xFFF6EE, 0x0F0D13)
        let barre = UINavigationBar.appearance()
        barre.largeTitleTextAttributes = [.font: arrondie(32, .heavy), .foregroundColor: encre]
        barre.titleTextAttributes = [.font: arrondie(17, .bold), .foregroundColor: encre]
        // Les segments du système prennent l'allure des pastilles d'Olive : le choix à l'encre, le texte crème dessus.
        let segments = UISegmentedControl.appearance()
        segments.selectedSegmentTintColor = encre
        segments.setTitleTextAttributes([.font: arrondie(13, .semibold), .foregroundColor: encre], for: .normal)
        segments.setTitleTextAttributes([.font: arrondie(13, .heavy), .foregroundColor: creme], for: .selected)
    }
}

/// Un choix en pastilles (à la place des segments du système) : la pastille choisie à l'encre, les autres blanches en relief.
/// Elles se resserrent pour tenir toutes : la dernière de Progrès (« Muscu ») dépassait, et sa partie dans la marge ne répondait
/// pas au doigt. Au plus étroit, elles défilent, coupées là où elles cessent de répondre.
struct Pastilles<Valeur: Hashable>: View {
    let choix: [(valeur: Valeur, titre: String)]
    @Binding var selection: Valeur
    var libelle: String = ""

    var body: some View {
        ViewThatFits(in: .horizontal) {
            rangee(cotes: 16, espace: 8)
            rangee(cotes: 12, espace: 6)
            rangee(cotes: 8, espace: 4)
            rangee(cotes: 6, espace: 3)
            ScrollView(.horizontal, showsIndicators: false) { rangee(cotes: 16, espace: 8) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(libelle)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func rangee(cotes: CGFloat, espace: CGFloat) -> some View {
        HStack(spacing: espace) {
            ForEach(Array(choix.enumerated()), id: \.offset) { _, c in
                let choisi = c.valeur == selection
                Button {
                    withAnimation(.snappy(duration: 0.25)) { selection = c.valeur }
                } label: {
                    Text(c.titre)
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                        .foregroundStyle(choisi ? Theme.fond : Theme.encre)
                        .padding(.horizontal, cotes)
                        .frame(height: 40)
                        .background(choisi ? Theme.encre : Theme.carte, in: Capsule())
                        .background(Capsule().fill(choisi ? Color.clear : Theme.ombreCarte).offset(y: 3))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(choisi ? .isSelected : [])
            }
        }
        .padding(.horizontal, 2)
        .padding(.top, 2)
        .padding(.bottom, 5)
    }
}
