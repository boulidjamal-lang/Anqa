import SwiftUI
import AskesisCoeur

/// L'onglet « Progrès » : la page dit où l'on en est, une phrase par sujet (`PageProgres`) ; chaque ligne ouvre son détail sur la période
/// choisie (`DetailsProgres…`), qui ouvre les chiffres (`SuitesProgres`).
struct EcranProgres: View {
    /// Le + de la barre d'onglets touché ici (un compteur) : « Mesure ou bilan » s'ouvre.
    var ajoutDemande = 0
    /// « Progrès » touché dans la barre alors qu'on y est déjà (un compteur) : retour à la page.
    var retourDemande = 0
    /// Un détail est ouvert : le rond du profil lui laisse sa place, en haut à droite.
    @Binding var detailOuvert: Bool
    @Environment(Application.self) private var application
    @Environment(DiscussionHector.self) private var hector
    @Environment(\.scenePhase) private var phase
    @Environment(\.ecranDeDemonstration) private var demonstration
    /// La période des détails est gardée d'une ouverture à l'autre.
    @AppStorage("stats_periode") private var periodeGardee = "30"
    @State private var modele: ModeleProgres?
    /// Ce qui est ouvert par-dessus la page (`LieuProgres`).
    @State private var chemin: [String] = []
    /// La pesée du jour ou le poids visé, en cours de saisie.
    @State private var saisie: SaisieRapide?
    @State private var mesures: MesuresOuvertes?
    @State private var peseesOuvertes = false
    @State private var photos: PhotosOuvertes?
    /// « Mesure ou bilan » : la pesée, l'import de la balance, les mensurations, l'analyse d'Hector ; et ce qui la suit, une fois
    /// refermée.
    @State private var ajoutOuvert = false
    @State private var suite: (() -> Void)?
    @State private var programmeOuvert: ProgrammeOuvert?
    @State private var reglagesMuscu = false
    @State private var explication: MaintenanceOuverte?

    var body: some View {
        NavigationStack(path: $chemin) {
            Group {
                if let modele, let reperes = modele.reperes {
                    PageProgres(reperes: reperes, astuce: application.astuce(ecran: "stats", presentes: ["stats-onglets"]), ouvrir: { ouvrir($0.rawValue) },
                                agir: { agir($0, modele) }, hectorRepond: application.iaPourTexte)
                } else {
                    AttenteDePage()
                }
            }
            .navigationTitle("Progrès")
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { cle in
                if let modele, let lieu = LieuProgres(rawValue: cle) {
                    PageLieu(lieu: lieu, modele: modele, gestes: gestes(modele), choisir: { choisir($0, modele) }, ouvrir: { ouvrir($0.rawValue) })
                }
            }
        }
        .task {
            guard modele == nil else { return }
            // Pour les captures : toujours les 30 derniers jours, quel que soit le dernier choix.
            let ecran = ModeleProgres(application: application, periode: demonstration == nil ? periodeGardee : demonstration == "courbe-7j" ? "7" : "30")
            modele = ecran
            ouvrirDemande()
            preparerDemonstration(ecran)
        }
        .onChange(of: application.version) { _, _ in modele?.rafraichir() }
        .onChange(of: phase) { _, nouvelle in
            if nouvelle == .active { modele?.rafraichir() }
        }
        .onChange(of: application.progresDemande) { _, _ in ouvrirDemande() }
        .onChange(of: retourDemande) { _, _ in chemin = [] }
        .onChange(of: chemin.isEmpty, initial: true) { _, page in detailOuvert = !page }
        .auPlusDeLaBarre(ajoutDemande, pret: modele != nil) { ajoutOuvert = true }
        .sheet(item: $saisie) { saisie in
            FeuilleSaisieRapide(saisie: saisie) { saisie, verifie in modele?.valider(saisie, verifie: verifie) ?? .invalide }
        }
        .sheet(item: $mesures) { ouvertes in
            FeuilleMesures(saisie: ouvertes.saisie, mensurationsDabord: ouvertes.mensurationsDabord) { modele?.enregistrer($0, verifie: $1) ?? .invalide }
        }
        .sheet(isPresented: $ajoutOuvert, onDismiss: {
            suite?()
            suite = nil
        }) {
            FeuilleAjoutMesure {
                refermerLAjout { saisie = modele?.saisiePoids() }
            } mesurer: {
                refermerLAjout { mesures = MesuresOuvertes(modele?.mesures(), mensurationsDabord: true) }
            } analyser: {
                refermerLAjout { if let modele { hector.analyser(application, periode: modele) } }
            }
        }
        .sheet(isPresented: $peseesOuvertes) { FeuillePesees() }
        .sheet(item: $photos) { ouvertes in FeuillePhotos(modele: ouvertes.modele) }
        .sheet(item: $programmeOuvert) { ouvert in FeuilleProgrammeProgres(ouvert: ouvert) }
        .sheet(isPresented: $reglagesMuscu) { FeuilleReglagesMuscu(page: .zones) }
        .sheet(item: $explication) { o in FeuilleMaintenance(explication: o.explication) }
    }

    /// Deux touchers rapprochés n'ouvrent qu'une page.
    private func ouvrir(_ lieu: String) {
        if chemin.last != lieu { chemin.append(lieu) }
    }

    /// Un autre écran a demandé un détail (« Ta semaine » ouvre la force) : on l'ouvre, puis on oublie la demande.
    private func ouvrirDemande() {
        guard let sujet = application.progresDemande, modele != nil else { return }
        application.progresDemande = nil
        chemin = [sujet.rawValue]
    }

    private func choisir(_ cle: String, _ modele: ModeleProgres) {
        periodeGardee = cle
        if cle == "perso" { modele.choisirPerso() } else { modele.choisir(PeriodeProgres(cle: cle)) }
    }

    /// « Mesure ou bilan » se referme, puis ce qu'on y a choisi s'ouvre (iOS n'ouvre rien tant qu'elle se referme).
    private func refermerLAjout(puis faire: @escaping () -> Void) {
        suite = faire
        ajoutOuvert = false
    }

    /// Le bouton du conseil.
    private func agir(_ action: Reperes.Action, _ modele: ModeleProgres) {
        switch action {
        case .peser: saisie = modele.saisiePoids()
        case .pesees: peseesOuvertes = true
        case .but: saisie = modele.saisiePoidsVise()
        case .objectif: application.rappelTouche = "objectif"
        case .ajuster: withAnimation(.snappy) { modele.suivreLaBalance() }
        case .noter: ActionsRapides.partage.demandee = .repas
        case .idees(let question): hector.demander(application, question)
        case .seance: application.seanceDemandee = "ajout"
        case .cardio: application.seanceDemandee = "cardio-onglet"
        case .jour(let jour): application.jourDemande = jour
        case .seancePassee(let rang): application.seanceDemandee = "passee:\(rang)"
        }
    }

    private func gestes(_ modele: ModeleProgres) -> GestesProgres {
        GestesProgres(viser: { saisie = modele.saisiePoidsVise() },
                      pesees: { peseesOuvertes = true },
                      mesurer: { mesures = MesuresOuvertes(modele.mesures(), mensurationsDabord: $0) },
                      photos: { photos = PhotosOuvertes(modele: ModelePhotosProgression(application: application)) },
                      expliquer: { explication = MaintenanceOuverte(explication: $0) },
                      programme: { p in if let d = modele.detailDernierePassage(p) { programmeOuvert = ProgrammeOuvert(programme: p, derniere: d) } },
                      zones: { reglagesMuscu = true },
                      zonesPersonnalisees: application.depot?.coffre.profil["zonesPerso"] != nil)
    }

    // MARK: Les captures

    /// Ce qu'ouvre chaque nom de capture ; vide : la page.
    private static let lieux: [String: [LieuProgres]] = [
        "corps": [.poids], "courbe-7j": [.poids], "pesees": [.poids], "photos": [.poids], "mesures": [.poids, .mensurations],
        "compo": [.poids, .composition], "mensurations": [.poids, .mensurations],
        "nutrition": [.repas], "maintenance": [.repas], "nutrition2": [.repas, .chiffres], "proteines": [.repas, .proteines], "macros": [.repas, .macros],
        "aliments": [.repas, .aliments], "regularite": [.repas, .regularite],
        "muscu": [.force], "muscu2": [.force, .muscles], "reglages-zones": [.force, .muscles], "muscu3": [.force, .seances], "programme-progres": [.force, .seances],
        "records": [.force, .records], "niveau": [.force, .niveau], "progression": [.force, .exercice],
        "activite": [.cardio], "activite2": [.cardio, .pas], "minutes": [.cardio, .minutes], "allure": [.cardio, .allure],
        "resume": [], "ajout-mesure": [], "analyse-periode": [], "astuces-progres": [], "guide-progres": []
    ]

    /// Un nom de capture s'ouvre dans cet onglet (« progres-… » : la page d'un compte dans un cas particulier).
    static func demonstration(_ nom: String) -> Bool { lieux[nom] != nil || nom.hasPrefix("progres-") }

    private func preparerDemonstration(_ ecran: ModeleProgres) {
        guard let demonstration else { return }
        // « progres-vite.repas » : le détail d'une ligne, sur ce compte-là.
        let ouverts = Self.lieux[demonstration]?.map(\.rawValue) ?? demonstration.split(separator: ".").dropFirst().map(String.init)
        if !ouverts.isEmpty { chemin = ouverts }
        switch demonstration {
        case "photos": photos = PhotosOuvertes(modele: ModelePhotosProgression(application: application))
        case "mesures": mesures = MesuresOuvertes(ecran.mesures())
        case "ajout-mesure": ajoutOuvert = true
        case "pesees": peseesOuvertes = true
        case "analyse-periode": hector.analyser(application, periode: ecran)
        case "reglages-zones": reglagesMuscu = true
        case "astuces-progres": application.relancerAstuces(ouvrir: false)
        case "maintenance": if let m = ecran.synthese?.maintenance { explication = MaintenanceOuverte(explication: m.explication) }
        case "programme-progres":
            if let p = ecran.muscu?.programmes.first, let d = ecran.detailDernierePassage(p) { programmeOuvert = ProgrammeOuvert(programme: p, derniere: d) }
        default: break
        }
    }
}

/// La page de Progrès : le chemin jusqu'au but, une phrase par sujet, et une seule chose à faire. Elle parle d'aujourd'hui, sans période
/// à choisir, et tient entière à l'écran.
struct PageProgres: View {
    let reperes: Reperes
    var astuce: AstuceAffichee?
    /// Le rond du profil est posé en haut à droite : le titre lui laisse sa place.
    var rond = true
    let ouvrir: (Reperes.Sujet) -> Void
    /// Le bouton du conseil ; `nil` : les données d'un autre compte, rien ne s'y fait.
    var agir: ((Reperes.Action) -> Void)?
    /// « Des idées » pose sa question à Hector : sans lui, pas de bouton.
    var hectorRepond = false
    @Environment(\.margeBarreOlive) private var marge

    /// La marge du texte, un peu en retrait des cartes.
    static let bord: CGFloat = 18

    var body: some View {
        VStack(spacing: 0) {
            entete
            GeometryReader { g in
                let place = g.size.height - marge, air = enPlus(place, largeur: g.size.width - 2 * Self.bord)
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        // Le chemin parle du poids : le toucher ouvre son détail, comme sa ligne.
                        Button { ouvrir(.poids) } label: { CheminVue(haut: reperes.haut).contentShape(Rectangle()) }
                            .buttonStyle(.pose)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(reperes.haut.lu.isEmpty ? "Ton chemin" : reperes.haut.lu)
                            .accessibilityHint("Ouvre le détail du poids")
                            .accessibilityAddTraits(.isButton)
                            .padding(.top, 2)
                        Spacer(minLength: 6)
                        if astuce != nil { EmplacementAstuce(affichee: astuce, id: "stats-onglets").padding(.bottom, 14) }
                        legende
                        ForEach(reperes.lignes) { ligne in
                            LigneRepere(ligne: ligne, premiere: ligne.id == reperes.lignes.first?.id, air: air) { ouvrir(ligne.sujet) }
                        }
                        Spacer(minLength: 8)
                        CarteConseil(conseil: reperes.conseil, agir: action)
                        // (Les données d'un autre compte, dans l'Administration : pas d'aide.)
                        if rond { BoutonGuide(guide: .progres).frame(height: BoutonGuide.hauteur).padding(.top, 6) }
                    }
                    .padding(.horizontal, Self.bord)
                    .padding(.bottom, 8)
                    .frame(minHeight: max(0, place), alignment: .top)
                }
                .margeBas(marge)
            }
        }
        .background { Theme.fond.ignoresSafeArea() }
        .ignoresSafeArea(.keyboard)
        .animation(.snappy, value: astuce?.astuce.id)
        .sensoryFeedback(.success, trigger: reperes.conseil) { avant, _ in avant.action == .ajuster }
    }

    /// Ce que fait le bouton du conseil, s'il en a un.
    private var action: (() -> Void)? {
        guard let agir, let action = reperes.conseil.action else { return nil }
        if case .idees = action, !hectorRepond { return nil }
        return { agir(action) }
    }

    /// Ce que chaque ligne prend en plus (ou en moins) en haut et en bas : serrées sur un petit iPhone, elles respirent sur un grand, et la
    /// page reste entière. Les deux vides de la page se partagent le reste.
    private func enPlus(_ place: CGFloat, largeur: CGFloat) -> CGFloat {
        let chemin = largeur * CheminVue.rapport
        let libre = place - 2 - chemin - 24 - 4 * LigneRepere.hauteur - CarteConseil.hauteur - 8 - (rond ? BoutonGuide.hauteur + 6 : 0)
        return min(4, max(-3, (libre - 40) / 8))
    }

    private var entete: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(reperes.haut.titre)
                .font(.system(size: 28, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.encre)
            Text(ressort: sous)
                .font(.system(size: 15, weight: .medium))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 1)
        .padding(.bottom, 4)
        .padding(.leading, Self.bord)
        .padding(.trailing, rond ? 16 + RondProfil.zone + 8 : Self.bord)
        .background { FonduEnTete() }
        .zIndex(1)
    }

    /// « À ce rythme, tu y es à la **mi-février**. »
    private var sous: String {
        let h = reperes.haut
        return h.fort.isEmpty ? h.sous : h.sous.replacingOccurrences(of: h.fort, with: "**\(h.fort)**")
    }

    private var legende: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("Où tu en es")
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.encre)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                Circle().fill(Theme.encre).frame(width: 10, height: 10)
                Text("toi")
                Capsule().fill(Theme.ideal).frame(width: 22, height: 8).padding(.leading, 7)
                Text("l'idéal")
            }
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(Theme.gris)
            .accessibilityHidden(true)
        }
        .lineLimit(1)
        .frame(height: 24)
    }
}

/// La seule chose à faire, dite par Hector au bas de la page.
private struct CarteConseil: View {
    static let hauteur: CGFloat = 62
    let conseil: Reperes.Conseil
    let agir: (() -> Void)?

    var body: some View {
        HStack(spacing: 10) {
            Olive(humeur: .contente, taille: 44, immobile: true)
            VStack(alignment: .leading, spacing: 1) {
                Text(conseil.titre).font(.system(size: 15.5, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre)
                Text(conseil.sous).font(.system(size: 13.5, weight: .medium)).foregroundStyle(Theme.gris)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if let agir, !conseil.bouton.isEmpty {
                Button(conseil.bouton, action: agir).buttonStyle(.petit)
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 12)
        .frame(height: Self.hauteur - 4)
        .carteOlive(24)
        .padding(.bottom, 4)
        // Au bord des autres cartes de l'app, le texte de la page étant un peu en retrait.
        .padding(.horizontal, -2)
    }
}
