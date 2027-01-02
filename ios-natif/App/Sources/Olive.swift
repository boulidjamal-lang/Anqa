import SwiftUI
import UIKit

// Le style « Olive » (son nom de code, resté quand le personnage est devenu Hector) : le personnage, le gros bouton corail en relief, les cartes à ombre pleine, la barre d'onglets
// Jour · Séance · + · Progrès, et le fond sable de toutes les listes.

/// Hector, le coach : un hoplite dessiné à l'encre, au casque ouvert en T comme l'icône de l'app. Il cligne des yeux et respire
/// doucement. Le dessin est une image (`Ressources/Assets.xcassets/olive-…`, une pour le clair, une pour le sombre) ; les yeux,
/// eux, sont tracés ici : ce sont eux qui donnent l'humeur.
struct Olive: View {
    enum Humeur { case contente, joyeuse, concentree }
    /// La cape de tous les jours, l'haltère des séances.
    enum Pose: String { case cape, haltere }

    var humeur: Humeur = .contente
    var pose: Pose = .cape
    /// Un salut de la tête à l'arrivée.
    var salue = false
    var taille: CGFloat = 80
    /// Immobile (les petites vignettes, les listes) : ni clignement, ni respiration.
    var immobile = false

    @Environment(\.accessibilityReduceMotion) private var reduireMouvements
    @Environment(\.colorScheme) private var schema
    @State private var yeuxFermes = false
    @State private var inspire = false
    @State private var incline = false

    /// En petit, les hachures se brouillent : la tête seule, au trait plus gras.
    private var tete: Bool { taille < 50 }
    private var nom: String { "olive-" + (tete ? "tete" : pose.rawValue) + (schema == .dark ? "-sombre" : "") }
    /// Le cadre de l'image dans le repère du dessin (512 de haut) : où elle commence, sa largeur.
    private var cadre: (x: CGFloat, largeur: CGFloat) { tete ? (72, 370) : pose == .haltere ? (46, 464) : (46, 424) }

    var body: some View {
        Image(nom)
            .resizable()
            .interpolation(.high)
            .overlay {
                Yeux(humeur: humeur, ouverture: yeuxFermes && humeur != .joyeuse ? 0.12 : 1, tete: tete, origine: cadre.x)
                    .fill(Color(uiColor: UIColor(hexa: schema == .dark ? 0x17121F : 0xFFFDF8)))
            }
            .frame(width: taille * cadre.largeur / 512, height: taille)
            // La boucle ne tient que la respiration : par `withAnimation`, elle emportait les couleurs qui changeaient au même instant.
            .animation(inspire ? .easeInOut(duration: 2.2).repeatForever(autoreverses: true) : nil) { $0.scaleEffect(x: 1, y: inspire ? 1.018 : 1, anchor: .bottom) }
            .rotationEffect(.degrees(incline ? -5 : 0), anchor: .bottom)
            .accessibilityHidden(true)
            .task(id: immobile || reduireMouvements) {
                guard !immobile, !reduireMouvements else { return }
                inspire = true
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(Double.random(in: 2.8...5.2)))
                    if Task.isCancelled { break }
                    yeuxFermes = true
                    try? await Task.sleep(for: .milliseconds(130))
                    yeuxFermes = false
                }
            }
            .task(id: salue) {
                guard salue, !immobile, !reduireMouvements else { return }
                try? await Task.sleep(for: .milliseconds(350))
                withAnimation(.easeOut(duration: 0.22)) { incline = true }
                try? await Task.sleep(for: .milliseconds(260))
                withAnimation(.spring(duration: 0.5, bounce: 0.45)) { incline = false }
            }
    }

    /// Les deux yeux, dans les bras du T. Tracés dans le repère du casque, puis posés là où l'image le montre.
    private struct Yeux: Shape {
        let humeur: Humeur
        /// 1 : ouverts ; presque 0 : le clignement.
        let ouverture: CGFloat
        let tete: Bool
        let origine: CGFloat

        func path(in rect: CGRect) -> Path {
            var o = Path()
            switch humeur {
            case .contente:
                o.move(to: CGPoint(x: 173, y: 233))
                o.addLine(to: CGPoint(x: 231, y: 239))
                o.addLine(to: CGPoint(x: 223, y: 256))
                o.addCurve(to: CGPoint(x: 173, y: 233), control1: CGPoint(x: 205, y: 258), control2: CGPoint(x: 184, y: 249))
            case .concentree:
                o.move(to: CGPoint(x: 172, y: 235))
                o.addLine(to: CGPoint(x: 231, y: 246))
                o.addLine(to: CGPoint(x: 224, y: 256))
                o.addCurve(to: CGPoint(x: 172, y: 235), control1: CGPoint(x: 205, y: 256), control2: CGPoint(x: 187, y: 248))
            case .joyeuse:
                o.move(to: CGPoint(x: 171, y: 252))
                o.addCurve(to: CGPoint(x: 226, y: 258), control1: CGPoint(x: 180, y: 230), control2: CGPoint(x: 214, y: 230))
                o.addCurve(to: CGPoint(x: 171, y: 252), control1: CGPoint(x: 212, y: 246), control2: CGPoint(x: 188, y: 243))
            }
            o.closeSubpath()
            // Le clignement écrase l'œil sur sa ligne du milieu.
            o = o.applying(CGAffineTransform(translationX: 0, y: 246 * (1 - ouverture)).scaledBy(x: 1, y: ouverture))
            var deux = o
            deux.addPath(o.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 512, ty: 0)))
            // Du casque à l'image : le buste est réduit à 83 %, la tête seule à 94 %.
            let k: CGFloat = tete ? 0.94 : 0.83
            let haut: CGFloat = tete ? 256 - 252 * k : 8 + 8 * k
            let e = rect.height / 512
            return deux.applying(CGAffineTransform(a: k * e, b: 0, c: 0, d: k * e, tx: (256 - 256 * k - origine) * e, ty: haut * e))
        }
    }
}

/// La carte d'Hector sur l'écran Jour, basse exprès : son petit portrait, ce qu'il dit, et la bulle ronde qui ouvre la conversation.
struct CarteHector<Contenu: View>: View {
    /// Ouvre la conversation (`nil` : pas de bouton).
    var discuter: (() -> Void)?
    @ViewBuilder var contenu: Contenu

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Olive(humeur: .contente, salue: true, taille: 56)
            contenu.frame(maxWidth: .infinity, alignment: .leading)
            if let discuter { BoutonDiscuterOlive(action: discuter) }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .tuilePastel(.hector, rayon: 24)
        // La place de son ombre : la ligne de la liste la couperait.
        .padding(.bottom, 4)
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

/// Le même bouton corail en relief, en petit : l'action d'une ligne ou d'une carte (« Accepter », « Ajouter », « Rejoindre »).
struct BoutonOlivePetit: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Corps(configuration: configuration) }

    private struct Corps: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var actif

        var body: some View {
            let presse = configuration.isPressed && actif
            configuration.label
                .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                // Son mot en entier : c'est le texte d'à côté qui se serre.
                .fixedSize()
                .padding(.horizontal, 14)
                .frame(minHeight: 34)
                .background(Theme.corail, in: Capsule())
                .offset(y: presse ? 2.5 : 0)
                .background(Capsule().fill(Theme.corailOmbre).offset(y: 3))
                .padding(.bottom, 3)
                .opacity(actif ? 1 : 0.45)
                .contentShape(Rectangle().inset(by: -5))
                .animation(.snappy(duration: 0.12), value: presse)
        }
    }
}

extension ButtonStyle where Self == BoutonOlivePetit {
    static var petit: BoutonOlivePetit { BoutonOlivePetit() }
}

/// Une partie d'une liste posée sur le fond, sans carte (les anneaux du jour, la chaussure et la gourde, « Ta semaine », les programmes).
/// L'écart avec ses voisines est dans sa ligne : ce qui en dépasse un peu, comme l'eau qu'on verse, n'est pas coupé. Et la ligne va d'un
/// bord de l'écran à l'autre : iOS rogne le contenu aux coins arrondis de ses blocs (la première lettre d'un titre, la dernière d'un nombre).
struct SurLeFond<Contenu: View>: View {
    /// Pour y faire défiler la liste (`scrollTo`).
    let id: String
    let ecart: CGFloat
    /// La ligne du dessus a déjà l'écart en bas : pas un deuxième en haut, qui ferait un trou.
    var suite = false
    @ViewBuilder let contenu: Contenu

    var body: some View {
        let ligne = contenu.padding(.top, suite ? 0 : ecart).padding(.bottom, ecart)
        if #available(iOS 26.0, *) {
            SwiftUI.Section { posee(AuBordDesCartes { ligne }) }
                .listSectionSpacing(0)
                .listSectionMargins(.horizontal, 0)
        } else {
            SwiftUI.Section { posee(ligne) }
                .listSectionSpacing(0)
        }
    }

    private func posee(_ ligne: some View) -> some View {
        ligne.listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden).id(id)
    }
}

/// Dans une ligne qui va d'un bord de l'écran à l'autre, met le contenu au bord des cartes. C'est la marge des listes d'iOS : 20 points sur
/// les grands iPhone (dès 414 points de large), 16 sur les autres (`scenePadding` n'en met que 16 partout).
private struct AuBordDesCartes: Layout {
    private func marge(_ largeur: CGFloat) -> CGFloat { largeur >= 414 ? 20 : 16 }

    private func place(_ proposition: ProposedViewSize, _ largeur: CGFloat) -> ProposedViewSize {
        ProposedViewSize(width: max(0, largeur - 2 * marge(largeur)), height: proposition.height)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let contenu = subviews.first else { return .zero }
        guard let largeur = proposal.width, largeur.isFinite else { return contenu.sizeThatFits(proposal) }
        return CGSize(width: largeur, height: contenu.sizeThatFits(place(proposal, largeur)).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.minX + marge(bounds.width), y: bounds.minY), proposal: place(proposal, bounds.width))
    }
}

extension View {
    /// Une carte d'Olive : fond blanc arrondi et ombre pleine en bas.
    func carteOlive(_ rayon: CGFloat = 24, fond: Color = Theme.carte, ombre: Color = Theme.ombreCarte) -> some View {
        let forme = RoundedRectangle(cornerRadius: rayon, style: .continuous)
        return self
            .background(fond, in: forme)
            .background(forme.fill(ombre).offset(y: 4))
    }

    /// Des cartes posées dans une ligne de liste, d'un bord à l'autre et sans le fond de la ligne : la place de leur ombre en bas, que la
    /// ligne couperait.
    func ligneDeCartes() -> some View {
        self.padding(.bottom, 4)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
    }

    /// Des tuiles côte à côte, toutes de la hauteur de la plus grande (chacune accepte `maxHeight: .infinity`).
    func memeHauteur() -> some View { fixedSize(horizontal: false, vertical: true) }

    /// Une tuile teintée (un chiffre, ce que dit Hector, ce qui est fini) : son fond et son ombre de la même teinte.
    func tuilePastel(_ pastel: Pastel, rayon: CGFloat = 24) -> some View {
        carteOlive(rayon, fond: pastel.fond, ombre: pastel.ombre)
    }

    /// Le fond sable d'Olive derrière une liste ou un formulaire.
    func fondOlive() -> some View {
        self.scrollContentBackground(.hidden)
            .background { Theme.fond.ignoresSafeArea() }
    }
}

/// Le fond d'une ligne : la couleur des cartes, nuancée le temps qu'on la touche (iOS ne nuance que ses propres fonds). Le sien vire au
/// gris froid en sombre, et au gris beige dans une feuille à mi-hauteur.
private struct FondDeLigne: UIViewRepresentable {
    func makeUIView(context: Context) -> Vue { Vue() }
    func updateUIView(_ vue: Vue, context: Context) {}

    final class Vue: UIView {
        private weak var cellule: UICollectionViewCell?
        private var suivis: [NSKeyValueObservation] = []

        override init(frame: CGRect) {
            super.init(frame: frame)
            backgroundColor = Theme.uiCarte
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            suivre()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            suivre()
        }

        /// La cellule qui porte ce fond : elle dit quand on la touche.
        private func suivre() {
            var vue = superview
            while let celle = vue, !(celle is UICollectionViewCell) { vue = celle.superview }
            let trouvee = window == nil ? nil : vue as? UICollectionViewCell
            guard trouvee !== cellule else { return }
            cellule = trouvee
            suivis = []
            guard let trouvee else { return }
            suivis = [
                trouvee.observe(\.isHighlighted) { [weak self] _, _ in MainActor.assumeIsolated { self?.teinter() } },
                trouvee.observe(\.isSelected) { [weak self] _, _ in MainActor.assumeIsolated { self?.teinter() } }
            ]
            teinter()
        }

        private func teinter() {
            let touchee = cellule.map { $0.isHighlighted || $0.isSelected } ?? false
            let couleur = touchee ? Theme.uiCarteTouchee : Theme.uiCarte
            guard couleur !== backgroundColor else { return }
            // Tout de suite sous le doigt, en douceur quand il part (comme iOS).
            UIView.animate(withDuration: touchee ? 0 : 0.3) { self.backgroundColor = couleur }
        }
    }
}

/// Les listes de l'app : celles de SwiftUI, posées sur le fond sable d'Olive (les lignes ont la couleur des cartes), avec en bas
/// la place de la barre d'Olive quand elles sont dans un onglet.
/// Ce nom cache celui de SwiftUI dans ce module : chaque `List { … }` de l'app passe par ici.
struct List<Contenu: View>: View {
    @Environment(\.margeBarreOlive) private var marge
    private let contenu: Contenu

    init(@ViewBuilder content: () -> Contenu) {
        contenu = content()
    }

    var body: some View {
        // Une ligne qui a déjà son fond (un titre sans carte, une teinte) le garde.
        SwiftUI.List { contenu.listRowBackground(FondDeLigne()) }.fondOlive().margeBas(marge)
    }
}

/// Les formulaires de l'app, sur le même fond sable (même principe que `List`).
struct Form<Contenu: View>: View {
    @Environment(\.margeBarreOlive) private var marge
    private let contenu: Contenu

    init(@ViewBuilder content: () -> Contenu) {
        contenu = content()
    }

    var body: some View {
        SwiftUI.Form { contenu.listRowBackground(FondDeLigne()) }.fondOlive().margeBas(marge)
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
/// système, leur pied au gris de l'app (même principe que `List` : ce nom masque celui de SwiftUI dans toute l'app).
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
        // Un pied vide le reste : seul un vrai texte passe au gris de l'app.
        if Pied.self == EmptyView.self { section(pied) } else { section(pied.foregroundStyle(Theme.gris)) }
    }

    @ViewBuilder private func section(_ bas: some View) -> some View {
        if Entete.self == EmptyView.self {
            SwiftUI.Section { contenu } header: { entete } footer: { bas }
        } else {
            SwiftUI.Section {
                contenu
            } header: {
                entete
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.encre, Theme.gris)
                    .textCase(nil)
            } footer: {
                bas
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

/// La barre du bas, la même pour tous : Jour · Séance · Progrès, à largeur égale dans leur capsule, et le + à part, à droite,
/// sous le pouce : il ajoute ce qu'on regarde, un repas, une séance, une mesure ou un bilan. Le profil n'a pas d'onglet : il s'ouvre par le rond en haut à droite (`RondProfil`), et l'Administration y est
/// rangée.
struct BarreOnglets: View {
    /// Le contenu commence à s'effacer juste au-dessus de la barre.
    static let fondu: CGFloat = 8
    /// La place à garder sous le contenu de chaque onglet pour que la barre ne cache rien : la barre (62), son pied (6) et le
    /// fondu ; la fin d'une liste reste entière.
    static let hauteur: CGFloat = 68 + fondu

    @Binding var onglet: String
    /// L'appui long sur le + : une pesée, un repas, un produit à scanner, une séance, du cardio, de n'importe quel onglet.
    var ouvrir: (ActionRapide) -> Void = { _ in }
    var ajouter: () -> Void
    @Namespace private var espace

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 0) {
                element("repas", "Jour", "house.fill")
                element("seance", "Séance", "dumbbell.fill")
                element("progres", "Progrès", "chart.line.uptrend.xyaxis")
            }
            .padding(5)
            .frame(height: 62)
            .carteOlive(31)
            Menu {
                ForEach(ActionRapide.allCases) { action in
                    Button { ouvrir(action) } label: { Label(action.titre, systemImage: action.symbole) }
                }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: 62, height: 62)
                    .background(Theme.corail, in: Circle())
                    .background(Circle().fill(Theme.corailOmbre).offset(y: 4))
            } primaryAction: {
                ajouter()
            }
            .menuStyle(.button)
            .buttonStyle(BoutonRond())
            .visite("plus")
            .menuOrder(.fixed)
            .accessibilityLabel(["seance": "Ajouter une séance", "progres": "Ajouter une mesure ou un bilan"][onglet] ?? "Ajouter un repas")
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
        .animation(.snappy(duration: 0.28), value: onglet)
        .sensoryFeedback(.selection, trigger: onglet)
    }

    private func element(_ id: String, _ titre: String, _ symbole: String) -> some View {
        let choisi = onglet == id
        return Button {
            onglet = id
        } label: {
            VStack(spacing: 3) {
                Image(systemName: symbole).font(.system(size: 19, weight: .bold)).frame(height: 22)
                Text(titre).font(.system(size: 11, weight: choisi ? .heavy : .bold, design: .rounded))
            }
            .foregroundStyle(choisi ? Theme.accentSurSable : Theme.gris)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                // L'onglet ouvert : une pastille sable, qui glisse de l'un à l'autre.
                if choisi { Capsule().fill(Theme.creux).matchedGeometryEffect(id: "choisi", in: espace) }
            }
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

/// Ce que le + de la barre ouvre dans un onglet ; touché avant que l'écran soit prêt, il attend.
private struct AuPlusDeLaBarre: ViewModifier {
    /// Ses touchers, comptés par la barre.
    let demande: Int
    let pret: Bool
    let ouvrir: () -> Void
    @State private var servi = 0

    func body(content: Content) -> some View {
        content
            .onChange(of: demande) { _, _ in suivre() }
            .onChange(of: pret, initial: true) { _, _ in suivre() }
    }

    private func suivre() {
        guard pret, demande != servi else { return }
        servi = demande
        ouvrir()
    }
}

extension View {
    /// Le + de la barre, dans cet onglet : `demande` compte ses touchers, `ouvrir` montre ce qu'on y ajoute.
    func auPlusDeLaBarre(_ demande: Int, pret: Bool, ouvrir: @escaping () -> Void) -> some View {
        modifier(AuPlusDeLaBarre(demande: demande, pret: pret, ouvrir: ouvrir))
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
        let barre = UINavigationBar.appearance()
        barre.largeTitleTextAttributes = [.font: arrondie(32, .heavy), .foregroundColor: Theme.uiEncre]
        barre.titleTextAttributes = [.font: arrondie(17, .bold), .foregroundColor: Theme.uiEncre]
        // Les segments du système prennent l'allure des pastilles d'Olive : le choix à l'encre, le texte clair dessus.
        let segments = UISegmentedControl.appearance()
        segments.selectedSegmentTintColor = Theme.uiEncre
        segments.setTitleTextAttributes([.font: arrondie(13, .semibold), .foregroundColor: Theme.uiEncre], for: .normal)
        segments.setTitleTextAttributes([.font: arrondie(13, .heavy), .foregroundColor: Theme.uiFond], for: .selected)
    }
}

/// Un champ de chiffres touché se choisit tout entier : le nouveau nombre remplace l'ancien, sans l'effacer d'abord. Partout dans
/// l'app, d'un seul endroit ; un champ de texte (un nom, une note) garde son curseur là où on le pose.
@MainActor
enum ChiffresTouches {
    private static var suivi: NSObjectProtocol?

    static func installer() {
        guard suivi == nil else { return }
        suivi = NotificationCenter.default.addObserver(forName: UITextField.textDidBeginEditingNotification, object: nil, queue: .main) { n in
            MainActor.assumeIsolated {
                guard let champ = n.object as? UITextField, [.decimalPad, .numberPad, .numbersAndPunctuation].contains(champ.keyboardType), !champ.isSecureTextEntry else { return }
                // Après le toucher : iOS pose d'abord le curseur sous le doigt.
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(30))
                    guard champ.isFirstResponder, champ.text?.isEmpty == false else { return }
                    champ.selectedTextRange = champ.textRange(from: champ.beginningOfDocument, to: champ.endOfDocument)
                }
            }
        }
    }
}

/// Le nombre de choses qui attendent, posé sur le coin d'un rond ou d'un onglet.
struct PastilleNombre: View {
    let n: Int
    init(_ n: Int) { self.n = n }

    var body: some View {
        Text("\(n)")
            .font(.system(size: 11.5, weight: .black, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 5)
            .frame(minWidth: 19, minHeight: 19)
            .background(Capsule().fill(Theme.corail).stroke(Theme.fond, lineWidth: 2.5))
    }
}

/// Un choix en pastilles (à la place des segments du système) : la pastille choisie à l'encre, les autres blanches en relief.
/// Elles se resserrent pour tenir toutes : la dernière de Progrès (« Muscu ») dépassait, et sa partie dans la marge ne répondait
/// pas au doigt. Au plus étroit, elles défilent, coupées là où elles cessent de répondre.
struct Pastilles<Valeur: Hashable>: View {
    let choix: [(valeur: Valeur, titre: String)]
    @Binding var selection: Valeur
    var libelle: String = ""
    /// Ce qui attend dans un onglet (des demandes) : combien, dans son coin, et la phrase que dit VoiceOver.
    var attente: [Valeur: (nombre: Int, dit: String)] = [:]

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
                        .overlay(alignment: .topTrailing) { if let a = attente[c.valeur] { PastilleNombre(a.nombre).offset(x: 1, y: -2) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(c.titre + (attente[c.valeur].map { ", " + $0.dit } ?? ""))
                .accessibilityAddTraits(choisi ? .isSelected : [])
            }
        }
        .padding(.horizontal, 2)
        .padding(.top, 2)
        .padding(.bottom, 5)
    }
}
