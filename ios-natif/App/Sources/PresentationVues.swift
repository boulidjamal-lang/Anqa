import SwiftUI
import AskesisCoeur

/// À quoi sert Askēsis, avant de créer son compte : le but, puis ce qu'il y a dedans (manger, s'entraîner, progresser) et en quoi
/// ça aide, avec les vrais écrans. Quatre pages qu'on fait glisser ; elle se revoit dans Mon profil › Affichage et aide.
struct EcranPresentation: View {
    /// Gardé sur l'iPhone : elle ne s'impose qu'une fois.
    static let cle = "presentation-vue"

    /// « Créer mon compte » et « J'ai déjà un compte » ; `nil` : revue depuis le profil, elle se ferme.
    var creer: (() -> Void)?
    var connecter: (() -> Void)?
    var fermer: () -> Void = {}
    @State var page = 0

    private struct Page: Identifiable {
        let id: Int
        let titre: String
        let image: String
        let points: [(symbole: String, texte: String)]
    }

    private static let pages = [
        Page(id: 1, titre: "Tes repas,\nen dix secondes", image: "vue-jour", points: [
            ("camera", "Une photo, un code-barres ou un nom : c'est noté"), ("gauge.with.needle", "Tu vois ce qu'il te reste à manger"),
            ("bubble.left", "Je te dis quoi ajuster, avant le dîner")]),
        Page(id: 2, titre: "Ta séance,\nguidée", image: "vue-encours", points: [
            ("play.rectangle", "Une vidéo pour voir le mouvement"), ("dumbbell", "La charge à mettre, d'après ta dernière fois"),
            ("timer", "Le repos se lance tout seul")]),
        Page(id: 3, titre: "Tes progrès,\nen clair", image: "vue-progres", points: [
            ("text.alignleft", "Une phrase par sujet, pas des tableaux"), ("arrow.right", "Un seul conseil : le prochain pas à faire"),
            ("heart", "Poids, repas, force et cardio au même endroit")]),
    ]
    private static let derniere = 3

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                but.tag(0)
                ForEach(Self.pages) { p in contenu(p).tag(p.id) }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            points
            Button(action: suite) {
                Text(libelle).frame(maxWidth: .infinity, minHeight: 30).contentTransition(.opacity)
            }
            .buttonStyle(BoutonOlive())
            .padding(.horizontal, 24)
            if let connecter {
                Button(action: connecter) { Text("J'ai déjà un compte").font(.system(size: 16, weight: .heavy, design: .rounded)).toucherLarge() }
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 14)
            }
        }
        .padding(.bottom, 14)
        .background(Theme.fond.ignoresSafeArea())
        .overlay(alignment: .topTrailing) {
            if creer == nil {
                Button("Fermer", action: fermer).fontWeight(.semibold).foregroundStyle(Theme.accent).padding(.horizontal, 20).padding(.top, 14)
            }
        }
    }

    private var libelle: String {
        page == 0 ? "Comment ça marche" : page < Self.derniere ? "Suivant" : creer == nil ? "J'ai compris" : "Créer mon compte"
    }

    private func suite() {
        if page < Self.derniere { withAnimation(.snappy) { page += 1 } } else if let creer { creer() } else { fermer() }
    }

    private var points: some View {
        HStack(spacing: 7) {
            ForEach(0...Self.derniere, id: \.self) { k in
                Capsule().fill(k == page ? Theme.encre : Theme.gris.opacity(0.3)).frame(width: k == page ? 24 : 8, height: 8)
            }
        }
        .animation(.snappy, value: page)
        .padding(.vertical, 16)
        .accessibilityElement()
        .accessibilityLabel("Page \(page + 1) sur \(Self.derniere + 1)")
    }

    /// La première page : le but, en trois phrases.
    private var but: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Olive(humeur: .joyeuse, pose: .haltere, salue: true, taille: 216)
                .padding(.top, 22)
                .frame(width: 232, height: 232, alignment: .bottom)
                .background(Pastel.hector.fond)
                .clipShape(Circle())
                .padding(.bottom, 26)
                .accessibilityHidden(true)
            Text("Mange juste.\nEntraîne-toi mieux.\nVois que ça marche.")
                .font(.system(size: 31, weight: .black, design: .rounded))
                .foregroundStyle(Theme.encre)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
            Text("Askēsis est ton coach de poche.\nTu notes ce que tu fais, je te dis quoi faire ensuite.")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.gris)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
    }

    private func contenu(_ p: Page) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(p.titre)
                .font(.system(size: 33, weight: .black, design: .rounded))
                .foregroundStyle(Theme.encre)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 22)
            TelephoneMini(image: p.image)
                .frame(maxWidth: .infinity, maxHeight: 400)
                // Le vide du bas ne prend que ce qu'il laisse.
                .layoutPriority(1)
                .padding(.top, 18)
            VStack(alignment: .leading, spacing: 13) {
                ForEach(p.points, id: \.texte) { LigneDePresentation(symbole: $0.symbole, texte: $0.texte) }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 6)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
    }
}

/// Une icône dans sa pastille et une phrase (la présentation, le plan de la première journée).
struct LigneDePresentation: View {
    let symbole: String
    let texte: String

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: symbole)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Theme.encre)
                .frame(width: 42, height: 42)
                .background(Theme.creux, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .accessibilityHidden(true)
            Text(texte)
                .font(.system(size: 16.5, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.encre)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

/// Le haut d'un vrai écran de l'app, dans un téléphone qui s'efface vers le bas.
private struct TelephoneMini: View {
    let image: String

    var body: some View {
        GeometryReader { g in
            let largeur = min(236, g.size.width)
            let forme = UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34, style: .continuous)
            Image(image)
                .resizable()
                .scaledToFill()
                .frame(width: largeur - 12, height: max(0, g.size.height - 6), alignment: .top)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous))
                .padding([.top, .horizontal], 6)
                .background(Theme.encre, in: forme)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                .frame(maxWidth: .infinity)
        }
        .frame(minHeight: 150)
        .accessibilityHidden(true)
    }
}

/// Personne n'est connecté : la présentation la première fois, puis la connexion (ou la création, si c'est ce qu'on y a choisi).
struct EcranAccueil: View {
    @Environment(\.ecranDeDemonstration) private var demonstration
    @AppStorage(EcranPresentation.cle) private var vue = false
    @State private var creation = false
    /// Passée cette fois-ci (les démonstrations ne lisent pas ce qui est gardé).
    @State private var passee = false

    /// Les captures de la connexion ne passent pas par la présentation.
    private var montree: Bool { demonstration.map { $0.hasPrefix("presentation") && !passee } ?? !vue }

    var body: some View {
        if montree {
            EcranPresentation(creer: { suite(creation: true) }, connecter: { suite(creation: false) }, page: Int(demonstration?.dropFirst("presentation".count) ?? "") ?? 0)
                .transition(.opacity)
        } else {
            EcranConnexion(creation: creation, presentation: { withAnimation { vue = false; passee = false } }).transition(.opacity)
        }
    }

    private func suite(creation oui: Bool) {
        creation = oui
        withAnimation { vue = true; passee = true }
    }
}
