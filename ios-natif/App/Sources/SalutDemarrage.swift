import SwiftUI
import AskesisCoeur

/// L'en-tête de l'écran du jour (style Olive) : le logo d'Askēsis, le palier de la saison dans son rond violet et sa barre d'XP (il ouvre
/// le palier et les badges), la série de jours suivis (la flamme) et la photo de profil (elle ouvre le profil). « Bonjour » ou « Bonsoir » et le nom d'utilisateur
/// remplacent le palier au démarrage de l'app (`majSalut`), puis s'effacent.
struct SalutDemarrage: View {
    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    /// Le salut est encore affiché (quelques secondes après le démarrage).
    let bonjour: Bool

    /// Le palier de la saison en cours, sa part déjà faite (0…1), le nom de la saison, et les jours suivis d'affilée.
    @State private var niveau = Niveau()
    /// La fenêtre du palier et des badges.
    @State private var palierOuvert = false

    /// La marge au-dessus et au-dessous de la photo : son halo dépasse de 7,5 points, sa lueur de 8 de plus.
    static let margeHalo: CGFloat = 16

    struct Niveau: Equatable {
        var palier = 0
        var part = 0.0
        var saison = ""
        var serie = 0
    }

    var body: some View {
        HStack(spacing: 12) {
            LogoAskesis().frame(width: 22, height: 30)
            Button { palierOuvert = true } label: {
                HStack(spacing: 10) {
                    Text("\(niveau.palier)")
                        .font(.system(size: 19, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                        .frame(width: 42, height: 42)
                        .background(Pastel.lavande.fort, in: Circle())
                        .background(Circle().fill(Pastel.lavande.texte).offset(y: 3))
                    VStack(alignment: .leading, spacing: 6) {
                        Group {
                            if bonjour {
                                Text(Salut.bonjour(application.maintenant, pseudo: application.pseudo))
                                    .transition(.opacity.combined(with: .move(edge: .leading)))
                            } else {
                                Text(niveau.saison.isEmpty ? "Palier \(niveau.palier)" : "Palier \(niveau.palier) · \(niveau.saison)")
                            }
                        }
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.encre)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Pastel.lavande.fond)
                                Capsule().fill(Pastel.lavande.fort)
                                    .frame(width: max(8, g.size.width * niveau.part))
                                    .animation(.spring(response: 0.6, dampingFraction: 0.8), value: niveau.part)
                            }
                        }
                        .frame(height: 9)
                        .frame(maxWidth: 160)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Palier \(niveau.palier)\(niveau.saison.isEmpty ? "" : " de la saison \(niveau.saison)"), \(Int((niveau.part * 100).rounded())) % vers le suivant")
            .accessibilityHint("Ouvre ton palier et tes badges")
            Spacer(minLength: 6)
            if niveau.serie > 0 {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill").foregroundStyle(Theme.corail)
                    Text("\(niveau.serie)").monospacedDigit()
                }
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.encre)
                .padding(.horizontal, 12)
                .frame(height: 38)
                .carteOlive(19)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(niveau.serie) jours suivis d'affilée")
            }
            RondProfil(taille: 42)
        }
        .padding(.horizontal, 16)
        // La rangée de la liste coupe ce qui dépasse : de la place pour le halo de la photo et sa lueur.
        .padding(.vertical, Self.margeHalo)
        .accessibilityElement(children: .contain)
        .task(id: application.version) { niveau = calculer() }
        .task { if demonstration == "palier-badges" { palierOuvert = true } }
        .sheet(isPresented: $palierOuvert) { FeuillePalierBadges() }
    }

    private func calculer() -> Niveau {
        guard let coffre = application.depot?.coffre else { return Niveau() }
        let calculs = Calculs(coffre: coffre, aujourdHui: application.aujourdHui())
        let passe = calculs.passeSaison()
        return Niveau(palier: passe.palier, part: Double(passe.pourcentage) / 100, saison: passe.saison.nom, serie: calculs.chiffresVitrine().dAffilee)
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
