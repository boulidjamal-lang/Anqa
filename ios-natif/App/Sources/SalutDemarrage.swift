import SwiftUI
import AskesisCoeur

/// L'en-tête de l'écran du jour (style Olive), posé au-dessus de la page qui défile dessous : le logo d'Askēsis, le palier de la saison
/// dans son rond (l'anneau autour est l'XP déjà gagnée vers le suivant) et les trois défis de la semaine ; la photo de profil, à droite,
/// est la même sur les trois onglets (`RondProfil`). Au lancement, les défis se montrent quelques secondes puis rentrent dans le
/// palier ; « Bonjour » ou « Bonsoir » et le nom d'utilisateur prennent leur place, puis s'effacent. Un autre jour affiché : sa date et
/// le retour à aujourd'hui. Toucher le palier ressort les défis, ou les range ; toucher un défi ouvre son détail.
struct SalutDemarrage: View {
    /// L'écran du jour.
    let ecran: ModeleRepas
    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    @Environment(\.accessibilityReduceMotion) private var sansMouvement

    @State private var modele: ModeleSaison?
    @State private var fenetre: Fenetre?
    /// Le palier a été touché : le lancement ne range plus rien à la place de la personne.
    @State private var touche = false
    /// Un cran à chaque défi qui entre dans le palier ou en sort : il tressaille.
    @State private var passages = 0
    /// Ce qui est à l'écran à la place des défis.
    @State private var milieu: Milieu?
    /// Quand le dernier défi sera rentré : rien ne s'écrit par-dessus eux.
    @State private var libre = Date.distantPast

    private enum Milieu { case accueil, autreJour }

    private enum Fenetre: Identifiable {
        case badges
        /// Le passe de saison, sur le défi touché s'il y en a un.
        case passe(String?)
        var id: String {
            switch self {
            case .badges: return "badges"
            case .passe(let defi): return "passe-" + (defi ?? "")
            }
        }
    }

    static let hauteur: CGFloat = 44
    static let ecart: CGFloat = 12

    /// Ce qui prend la place des défis une fois rangés : la date d'un autre jour ; aujourd'hui, le mot d'accueil, le temps du lancement
    /// (une capture ne le montre que si elle le demande).
    private var voulu: Milieu? {
        guard !application.defisSortis else { return nil }
        if !ecran.estAujourdHui { return .autreJour }
        return application.salutAffiche && [nil, "salut", "lancement"].contains(demonstration) ? .accueil : nil
    }

    var body: some View {
        let sortis = application.defisSortis
        HStack(spacing: Self.ecart) {
            LogoAskesis().frame(width: 22, height: 30)
            if let passe = modele?.passe {
                Button {
                    touche = true
                    montrerDefis(!sortis)
                } label: {
                    RondPalier(passe: passe)
                        .keyframeAnimator(initialValue: 1.0, trigger: passages) { rond, echelle in
                            rond.scaleEffect(echelle)
                        } keyframes: { _ in
                            CubicKeyframe(1.1, duration: 0.08)
                            SpringKeyframe(1.0, duration: 0.34, spring: .bouncy)
                        }
                }
                .buttonStyle(.pose)
                .visite("palier")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Palier \(passe.palier) de la saison \(passe.saison.nom), \(passe.pourcentage) % vers le suivant")
                .accessibilityHint(sortis ? "Range les défis de la semaine" : "Montre les défis de la semaine")
                .accessibilityAddTraits(.isButton)
                // Les défis passent derrière lui.
                .zIndex(1)
            }
            ZStack(alignment: .leading) {
                Color.clear
                if let defis = modele?.passe.semaine, !defis.isEmpty {
                    DefisEnLigne(defis: defis, sortis: sortis) { fenetre = .passe($0.cle) }
                }
                switch milieu {
                case .accueil:
                    Text(Salut.bonjour(application.maintenant, pseudo: application.pseudo))
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.encre)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .transition(.opacity.combined(with: .move(edge: .leading)))
                case .autreJour:
                    autreJour.transition(.opacity)
                case nil:
                    EmptyView()
                }
            }
            // Ce qui s'écrit là attend que le dernier défi soit rentré ; il s'en va tout de suite quand on les ressort.
            .task(id: voulu) {
                let attente = libre.timeIntervalSinceNow
                if voulu != nil && attente > 0 { try? await Task.sleep(for: .seconds(attente)) }
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.3)) { milieu = voulu }
            }
        }
        .padding(.leading, 4)
        .padding(.trailing, RondProfil.zone + Self.ecart)
        .scenePadding(.horizontal)
        .frame(height: Self.hauteur)
        .background { FonduEnTete() }
        // Un autre jour choisi pendant que les défis sont sortis : ils se rangent, sa date prend leur place.
        .onChange(of: ecran.jour) { _, _ in
            guard !ecran.estAujourdHui, application.defisSortis else { return }
            touche = true
            montrerDefis(false)
        }
        .accessibilityElement(children: .contain)
        .sensoryFeedback(.selection, trigger: passages) { _, _ in touche }
        .task(id: application.version) {
            if let modele { modele.actualiser() } else { modele = ModeleSaison(application: application) }
        }
        .task {
            if demonstration == "palier-badges" { fenetre = .badges }
            if ["saison", "bilan-saison"].contains(demonstration ?? "") { fenetre = .passe(nil) }
            if demonstration == "defi" { fenetre = .passe("journees") }
            if demonstration == "salut" { application.defisSortis = false }
            await lancement()
        }
        .sheet(item: $fenetre) { f in
            switch f {
            case .badges: FeuillePalierBadges()
            case .passe(let defi):
                if let modele {
                    FeuillePasseSaison(modele: modele, defi: defi)
                        .presentationDetents(defi == nil ? [.large] : [.medium, .large])
                }
            }
        }
    }

    /// Au lancement de l'app : les défis restent le temps d'être lus, rentrent dans le palier, puis le mot d'accueil s'efface à son tour.
    private func lancement() async {
        guard application.salutAffiche, demonstration == nil || demonstration == "lancement" else { return }
        // Le logo de l'ouverture est encore par-dessus : leur temps commence quand il s'efface.
        while Demarrage.partage.ouverture && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)) }
        try? await Task.sleep(for: .seconds(3.5))
        guard !Task.isCancelled else { return }
        if !touche { montrerDefis(false) }
        try? await Task.sleep(for: .seconds(4.5))
        guard !Task.isCancelled else { return }
        withAnimation(.easeInOut(duration: 0.45)) { application.salutAffiche = false }
    }

    /// Un autre jour : sa date, et le retour.
    private var autreJour: some View {
        HStack(spacing: 10) {
            Text(ecran.jourEnCourt)
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.encre)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Button {
                withAnimation(.easeOut(duration: 0.25)) { ecran.aller(ecran.aujourdHui) }
            } label: {
                Text("Aujourd'hui")
                    .font(.system(size: 12.5, weight: .heavy))
                    .foregroundStyle(Theme.accentSurSable)
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(Theme.creux, in: Capsule())
                    .fixedSize()
                    .toucherLarge(8, cotes: 4)
            }
            .buttonStyle(.pose)
        }
    }

    /// Sort les trois défis du palier, ou les y range ; il tressaille à chacun qui passe.
    private func montrerDefis(_ oui: Bool) {
        guard application.defisSortis != oui else { return }
        let nombre = modele?.passe.semaine?.count ?? 0
        if !oui { libre = Date().addingTimeInterval(DefisEnLigne.duree(nombre) + 0.04) }
        application.defisSortis = oui
        guard !sansMouvement else {
            passages += 1
            return
        }
        Task {
            for i in 0..<nombre {
                try? await Task.sleep(for: .seconds(i > 0 ? DefisEnLigne.cadence : oui ? 0 : DefisEnLigne.trajet))
                passages += 1
            }
        }
    }
}

/// Le rond du profil, en haut à droite : ma photo et, en halo autour, le voyant de synchronisation. Il ouvre « Mon profil ». Le même
/// sur les trois onglets, posé une seule fois par-dessus eux (`Onglets`) : il ne bouge pas quand on passe de l'un à l'autre.
struct RondProfil: View {
    /// La place prise, plus large que la photo : toute entière, elle répond au doigt.
    static let zone: CGFloat = 44
    private static let photo: CGFloat = 32
    @Environment(Application.self) private var application

    var body: some View {
        Button { application.rappelTouche = "profil" } label: {
            BulleGymbro(pseudo: application.pseudo ?? "?", taille: Self.photo, avatar: application.profilSocial?.avatar, cadre: application.cadreChoisi())
                .overlay { HaloSynchro(synchro: application.synchro).padding(-Self.photo / 7) }
                .frame(width: Self.zone, height: Self.zone)
                .contentShape(Circle())
        }
        .buttonStyle(.pose)
        .accessibilityLabel("Mon profil")
        .accessibilityValue(HaloSynchro.texte(application.synchro))
    }
}

/// Derrière la rangée du haut d'un onglet : ce qui défile dessous s'efface, jusqu'au bord de l'écran.
struct FonduEnTete: View {
    var body: some View {
        VStack(spacing: 0) {
            Theme.fond
            LinearGradient(colors: [Theme.fond, Theme.fond.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 8)
        }
        .padding(.bottom, -6)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
    }
}

extension View {
    /// Le haut de Séance, aussi serré que celui de Jour : une seule rangée, à la hauteur du rond du profil et à sa
    /// gauche, qui reste en place quand la page défile. L'écran cache la barre du système : pas de grand titre, la barre du bas dit
    /// où l'on est.
    func rangeeDuHaut<Contenu: View>(@ViewBuilder _ contenu: () -> Contenu) -> some View {
        let rangee = HStack(spacing: SalutDemarrage.ecart) { contenu() }
        return safeAreaInset(edge: .top, spacing: 0) {
            rangee
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, RondProfil.zone + SalutDemarrage.ecart)
                .scenePadding(.horizontal)
                .frame(height: SalutDemarrage.hauteur)
                .background { FonduEnTete() }
                .accessibilityElement(children: .contain)
        }
    }
}

/// L'écart entre les cartes de Séance et de Progrès : les mêmes blocs rapprochés que sur Jour.
enum EcartOnglet {
    static let cartes: CGFloat = 16
}

/// Le voyant de synchronisation, en halo autour de la photo : olive quand tout est enregistré, entamé et qui tourne pendant
/// l'envoi, gris hors ligne (en attente d'envoi), rouge quand la synchronisation a échoué.
struct HaloSynchro: View {
    let synchro: Application.Synchro
    @State private var tourne = false
    @Environment(\.accessibilityReduceMotion) private var reduire
    @Environment(\.ecranDeDemonstration) private var demonstration

    static func texte(_ s: Application.Synchro) -> String {
        switch s {
        case .aJour: return "Tout est enregistré"
        case .enCours: return "Synchronisation en cours"
        case .enAttente: return "Hors ligne : en attente d'envoi"
        case .erreur: return "La synchronisation a échoué"
        }
    }

    private var couleur: Color {
        switch synchro {
        case .aJour, .enCours: return Theme.olive
        case .enAttente: return Theme.gris
        case .erreur: return Theme.alerte
        }
    }

    var body: some View {
        Group {
            if synchro == .enCours || demonstration == "halo" {
                Circle()
                    .trim(from: 0, to: 0.7)
                    .stroke(couleur, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    // La boucle ne tient que la rotation. Lancée par `withAnimation`, elle prenait tout ce qui changeait au même instant : un
                    // thème qui passe au sombre (l'app qui revient, la nuit qui tombe) faisait clignoter l'écran entier sans fin.
                    .animation(tourne ? .linear(duration: 0.9).repeatForever(autoreverses: false) : nil) { $0.rotationEffect(.degrees(tourne ? 360 : 0)) }
                    .onAppear {
                        tourne = !reduire
                        // Le test du clignotement : le thème change à l'instant où la boucle part.
                        if demonstration == "halo" { ThemeChoisi.appliquer("sombre") }
                    }
                    .onDisappear { tourne = false }
            } else {
                Circle().stroke(couleur, lineWidth: 3)
            }
        }
        .shadow(color: couleur.opacity(0.55), radius: 4)
        .animation(.easeInOut(duration: 0.3), value: synchro)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
