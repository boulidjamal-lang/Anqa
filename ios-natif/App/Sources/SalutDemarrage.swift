import SwiftUI
import AskesisCoeur

/// L'en-tête de l'écran du jour (style Olive) : le logo d'Askēsis, le palier de la saison dans son rond corail (l'anneau autour est
/// l'XP déjà gagnée vers le suivant ; il ouvre le palier et les badges), les trois défis de la semaine (ils ouvrent le passe de
/// saison) et la photo de profil (elle ouvre le profil). « Bonjour » ou « Bonsoir » et le nom d'utilisateur remplacent les défis au
/// démarrage de l'app (`majSalut`), puis s'effacent.
struct SalutDemarrage: View {
    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    /// Le salut est encore affiché (quelques secondes après le démarrage).
    let bonjour: Bool

    @State private var modele: ModeleSaison?
    /// La fenêtre du palier et des badges, et celle du passe de saison.
    @State private var palierOuvert = false
    @State private var passeOuvert = false

    /// La photo, et la marge au-dessus et au-dessous : son halo dépasse de 7,5 points, sa lueur de 8 de plus.
    static let photo: CGFloat = 42
    static let margeHalo: CGFloat = 16

    var body: some View {
        HStack(spacing: 12) {
            LogoAskesis().frame(width: 22, height: 30)
            if let passe = modele?.passe {
                Button { palierOuvert = true } label: { RondPalier(passe: passe) }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Palier \(passe.palier) de la saison \(passe.saison.nom), \(passe.pourcentage) % vers le suivant")
                    .accessibilityHint("Ouvre ton palier et tes badges")
                    .accessibilityAddTraits(.isButton)
            }
            if bonjour {
                Text(Salut.bonjour(application.maintenant, pseudo: application.pseudo))
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.encre)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity.combined(with: .move(edge: .leading)))
            } else if let defis = modele?.passe.semaine, !defis.isEmpty {
                Button { passeOuvert = true } label: { DefisEnLigne(defis: defis) }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Défis de la semaine : " + defis.map { "\($0.court) \($0.fait) sur \($0.but)" }.joined(separator: ", "))
                    .accessibilityHint("Ouvre le passe de saison")
                    .accessibilityAddTraits(.isButton)
                    .transition(.opacity)
            } else {
                Spacer(minLength: 0)
            }
            RondProfil(taille: Self.photo)
        }
        .padding(.horizontal, 16)
        // La rangée de la liste coupe ce qui dépasse : de la place pour le halo de la photo et sa lueur. Les défis, plus hauts que
        // la photo, tiennent dedans : la page ne bouge pas quand le salut leur laisse la place.
        .frame(height: Self.photo + 2 * Self.margeHalo)
        .accessibilityElement(children: .contain)
        .task(id: application.version) {
            if let modele { modele.actualiser() } else { modele = ModeleSaison(application: application) }
        }
        .task {
            if demonstration == "palier-badges" { palierOuvert = true }
            if ["saison", "bilan-saison"].contains(demonstration ?? "") { passeOuvert = true }
        }
        .sheet(isPresented: $palierOuvert) { FeuillePalierBadges() }
        .background {
            Color.clear.sheet(isPresented: $passeOuvert) {
                if let modele { FeuillePasseSaison(modele: modele) }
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

/// Le voyant de synchronisation, en halo autour de la photo : menthe quand tout est enregistré, un anneau corail qui tourne
/// pendant l'envoi, gris hors ligne (en attente d'envoi), rouge quand la synchronisation a échoué.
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
        case .aJour: return Pastel.menthe.fort
        case .enCours: return Theme.corail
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
