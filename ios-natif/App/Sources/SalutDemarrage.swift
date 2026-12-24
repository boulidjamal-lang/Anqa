import SwiftUI
import AskesisCoeur

/// L'en-tête de l'écran du jour (style Olive) : le logo d'Askēsis, le palier de la saison dans son rond corail (l'anneau autour est
/// l'XP déjà gagnée vers le suivant), les trois défis de la semaine et la photo de profil (elle ouvre le profil). Au lancement, les
/// défis se montrent quelques secondes puis rentrent dans le palier ; « Bonjour » ou « Bonsoir » et le nom d'utilisateur prennent
/// leur place, puis s'effacent. Toucher le palier ressort les défis, ou les range ; toucher un défi ouvre son détail.
struct SalutDemarrage: View {
    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    @Environment(\.accessibilityReduceMotion) private var sansMouvement

    @State private var modele: ModeleSaison?
    @State private var fenetre: Fenetre?
    /// Le palier a été touché : le lancement ne range plus rien à la place de la personne.
    @State private var touche = false
    /// Un cran à chaque défi qui entre dans le palier ou en sort : il tressaille.
    @State private var passages = 0
    /// Le mot d'accueil est à l'écran.
    @State private var accueil = false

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

    /// La photo, et la marge au-dessus et au-dessous : son halo dépasse de 7,5 points, sa lueur de 8 de plus.
    static let photo: CGFloat = 42
    static let margeHalo: CGFloat = 16
    static let ecart: CGFloat = 12

    /// Le mot d'accueil, à la place des défis une fois rangés, le temps du lancement (une capture ne le montre que si elle le demande).
    private var bonjour: Bool { application.salutAffiche && !application.defisSortis && [nil, "salut", "lancement"].contains(demonstration) }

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
                .buttonStyle(.plain)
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
                if accueil {
                    Text(Salut.bonjour(application.maintenant, pseudo: application.pseudo))
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.encre)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .transition(.opacity.combined(with: .move(edge: .leading)))
                }
            }
            // Le mot d'accueil attend que le dernier défi soit rentré (il s'écrivait par-dessus) ; il s'en va tout de suite quand on
            // les ressort.
            .task(id: bonjour) {
                if bonjour { try? await Task.sleep(for: .seconds(DefisEnLigne.duree(modele?.passe.semaine?.count ?? 0) + 0.04)) }
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.3)) { accueil = bonjour }
            }
            RondProfil(taille: Self.photo)
        }
        .padding(.horizontal, 16)
        // La rangée de la liste coupe ce qui dépasse : de la place pour le halo de la photo et sa lueur. Les défis, plus hauts que
        // la photo, tiennent dedans : la page ne bouge pas quand ils se rangent.
        .frame(height: Self.photo + 2 * Self.margeHalo)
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
        try? await Task.sleep(for: .seconds(3.5))
        guard !Task.isCancelled else { return }
        if !touche { montrerDefis(false) }
        try? await Task.sleep(for: .seconds(4.5))
        guard !Task.isCancelled else { return }
        withAnimation(.easeInOut(duration: 0.45)) { application.salutAffiche = false }
    }

    /// Sort les trois défis du palier, ou les y range ; il tressaille à chacun qui passe.
    private func montrerDefis(_ oui: Bool) {
        guard application.defisSortis != oui else { return }
        application.defisSortis = oui
        let nombre = modele?.passe.semaine?.count ?? 0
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

/// Le rond du profil, en haut à droite de Jour, Séance et Progrès : ma photo et, en halo autour, le voyant de synchronisation.
/// Il ouvre « Mon profil ».
struct RondProfil: View {
    @Environment(Application.self) private var application
    let taille: CGFloat
    /// La place prise, plus large que la photo : toute entière, elle répond au doigt.
    var zone: CGFloat?

    var body: some View {
        Button { application.rappelTouche = "profil" } label: {
            BulleGymbro(pseudo: application.pseudo ?? "?", taille: taille, avatar: application.profilSocial?.avatar, cadre: application.cadreChoisi())
                .overlay { HaloSynchro(synchro: application.synchro).padding(-taille / 7) }
                .frame(width: zone, height: zone)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Mon profil")
        .accessibilityValue(HaloSynchro.texte(application.synchro))
    }
}

/// Le rond du profil dans la barre du haut d'un onglet (Séance, Progrès), à la taille de ses voisins et sans leur bulle de verre.
struct RondProfilEnBarre: ToolbarContent {
    var body: some ToolbarContent {
        if #available(iOS 26.0, *) {
            ToolbarItem(placement: .topBarTrailing) { rond }.sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarTrailing) { rond }
        }
    }

    private var rond: some View { RondProfil(taille: 32, zone: 44) }
}

/// Le voyant de synchronisation, en halo autour de la photo : olive quand tout est enregistré, entamé et qui tourne pendant
/// l'envoi, gris hors ligne (en attente d'envoi), rouge quand la synchronisation a échoué.
struct HaloSynchro: View {
    let synchro: Application.Synchro
    @State private var tourne = false
    @Environment(\.accessibilityReduceMotion) private var reduire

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
            if synchro == .enCours {
                Circle()
                    .trim(from: 0, to: 0.7)
                    .stroke(couleur, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(tourne ? 360 : 0))
                    .onAppear {
                        guard !reduire else { return }
                        withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) { tourne = true }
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
