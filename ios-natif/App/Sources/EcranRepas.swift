import SwiftUI
import WidgetKit
import UIKit
import AskesisCoeur

/// « Jour » : l'objectif, ce qui a été mangé, Hector, les pas et l'eau, les quatre repas. Repas repliés, tout se voit sans défiler
/// (`DispositionJour`) ; un repas touché s'ouvre dessous.
struct EcranRepas: View {
    /// Le + de la barre d'onglets touché (un compteur) : l'ajout du repas du moment s'ouvre.
    var ajoutDemande = 0
    /// Un autre onglet s'est montré avant lui : il s'ouvre dans le fondu de l'un à l'autre.
    var apresUnAutre = false
    @Environment(Application.self) private var application
    @Environment(\.scenePhase) private var phase
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var modele: ModeleRepas?
    /// La feuille d'ajout, ouverte sur un repas.
    @State private var ajout: ModeleAjout?
    /// La quantité d'un aliment noté, en cours de modification.
    @State private var quantite: EditionQuantite?
    /// Les ingrédients d'un aliment venu d'une recette, à régler.
    @State private var ingredients: IngredientsOuverts?
    @State private var icone: IconeOuverte?
    /// La pesée, les pas ou une quantité d'eau, en cours de saisie.
    @State private var saisie: SaisieRapide?
    /// « Ta journée » : d'où vient l'objectif.
    @State private var journee = false
    @State private var touches = 0
    /// Ce que dit le coach du jour, et le dernier message écrit à l'écran.
    @State private var constats: [ConstatCoach] = []
    /// Le jour dont parle le coach.
    @State private var jourDuCoach = ""
    @State private var coachEcrit = ""
    /// La fiche d'une recette ouverte depuis le coach.
    @State private var recetteCoach: RecetteDuCoach?
    /// Ce qu'a donné la liaison avec Apple Santé (première étape des premiers pas).
    @State private var messageSante: String?
    @Environment(DiscussionHector.self) private var hector
    /// Les repas ouverts, dont les aliments se lisent sous « Tes repas du jour » ; tous repliés à l'ouverture de l'app et d'un jour à
    /// l'autre : l'écran entier se voit alors sans défiler.
    @State private var ouverts: Set<String> = []
    /// La hauteur des cartes qui portent du texte, mesurée : les autres se partagent le reste.
    @State private var hauteurResume: CGFloat = 147
    @State private var hauteurHector: CGFloat = 82

    var body: some View {
        NavigationStack {
            Group {
                if let modele {
                    contenu(modele)
                } else {
                    AttenteDePage()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .task {
            // La page attend la fin du fondu, sur le fond de l'app : créée pendant, elle grandissait depuis un coin de l'écran.
            if modele == nil && apresUnAutre { try? await Task.sleep(for: .milliseconds(350)) }
            if modele == nil {
                let ecran = ModeleRepas(application: application)
                // Un jour déjà demandé (l'app s'est ouverte ailleurs) : l'écran commence par lui.
                if let jour = application.jourDemande {
                    application.jourDemande = nil
                    ecran.aller(jour)
                }
                // Le coach est prêt avant le premier affichage : sa carte ne vient pas pousser le reste après coup.
                constats = ecran.constatsCoach()
                jourDuCoach = ecran.jour
                modele = ecran
                // Pour les captures : la feuille d'ajout ouverte sur le dîner.
                if ["ajout", "portion", "manuel", "recherche", "trouve", "code", "recherche-code", "recettes", "idees", "fiche-recette", "editeur-recette", "analyse", "analyse-apple", "analyse-saisie"].contains(demonstration ?? "") {
                    ajout = ModeleAjout(application: application, jour: ecran.jour, repas: "dinner")
                }
                // … ou la quantité du premier aliment du déjeuner.
                if demonstration == "quantite" { quantite = ecran.edition(repas: "lunch", rang: 0) }
                // … ou la pesée du jour.
                if demonstration == "pesee" { saisie = ecran.saisie(.poids) }
                if demonstration == "journee" || demonstration == "analyse-journee" { journee = true }
                // … ou la conversation avec Hector, une question déjà posée.
                if let question = ["olive": "Qu'est-ce que je mange ce soir ?", "olive-ajout": "Ajoute les frites que j'ai mangées ce midi",
                                   "olive-ajouts": "Ajoute des frites, un steak haché et une compote à mon déjeuner"][demonstration ?? ""] {
                    hector.ouvrir(application, jour: ecran)
                    Task {
                        try? await Task.sleep(for: .milliseconds(300))
                        await hector.modele?.envoyer(question)
                    }
                }
                // … ou la bulle d'Hector dans la fenêtre d'ajout.
                if demonstration == "astuces" {
                    application.relancerAstuces(ouvrir: false)
                    ajout = ModeleAjout(application: application, jour: ecran.jour, repas: "dinner")
                }
                // … ou la première journée guidée, au début.
                if demonstration == "premiers-pas" {
                    application.depot?.enregistrerPremiersPas(interets: PremiersPas.interets, masque: false)
                    ecran.rafraichir()
                }
                // … ou les ingrédients d'une portion de recette, notée au dîner.
                if demonstration == "ingredients" {
                    application.noterPortion(recette: "demo-porridge", jour: ecran.jour, repas: "dinner")
                    ecran.rafraichir()
                    let n = ecran.sections.first { $0.id == "dinner" }?.aliments.count ?? 1
                    ingredients = IngredientsOuverts(repas: "dinner", rang: n - 1)
                }
            }
        }
        .onChange(of: application.version) { _, _ in
            modele?.rafraichir()
            if let modele { ResumeWidget.publier(modele) }
        }
        // Progrès demande de vérifier un repas : son jour.
        .onChange(of: application.jourDemande) { _, _ in allerAuJourDemande() }
        .auPlusDeLaBarre(ajoutDemande, pret: modele != nil, ouvrir: ajouterLeRepasDuMoment)
        .onChange(of: phase) { _, nouvelle in
            if nouvelle == .active { modele?.rafraichir() }
            // En quittant l'app : le widget garde les derniers chiffres de la journée.
            if let modele { ResumeWidget.publier(modele) }
        }
    }

    /// On y va une fois Jour à l'écran, et la roulette roule jusqu'à ce jour : encore cachée, elle s'arrêtait des jours à côté.
    private func allerAuJourDemande() {
        guard let modele, let jour = application.jourDemande else { return }
        application.jourDemande = nil
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            withAnimation(.easeOut(duration: 0.25)) { modele.aller(jour) }
        }
    }

    private func ajouterLeRepasDuMoment() {
        guard let modele else { return }
        let heure = Calendar.current.component(.hour, from: application.maintenant)
        ajout = ModeleAjout(application: application, jour: modele.jour, repas: Calculs.repasDuMoment(heure: heure))
    }

    private func contenu(_ modele: ModeleRepas) -> some View {
        GeometryReader { g in
            ScrollViewReader { defilement in
                liste(modele, defilement, disposition(g.size.height))
                    .task {
                        // Pour les captures : un repas ouvert, avec ses aliments.
                        guard demonstration == "repas-liste" else { return }
                        try? await Task.sleep(for: .milliseconds(900))
                        ouvrir("breakfast", defilement)
                    }
            }
        }
    }

    /// La place de chaque carte dans un écran de cette hauteur, entre l'en-tête et la barre (deux points au-dessus de la semaine, huit
    /// au-dessus de la barre).
    private func disposition(_ hauteur: CGFloat) -> DispositionJour {
        let hectorParle = !constats.isEmpty || application.iaPourTexte
        // Deux points de marge en haut, et quatre d'air : remplie au point près, un arrondi suffirait à la faire défiler.
        let place = Double(hauteur - SalutDemarrage.hauteur - BarreOnglets.hauteur - 6)
        let cartes = ([SemaineRepas.hauteur, hauteurResume] + (hectorParle ? [hauteurHector] : [])).map { Double($0) }
        // « Comment marche cet écran » tient aussi, si la place y est ; sinon il attend dessous, et les repas restent entiers à l'écran.
        let avecAide = DispositionJour(place: place - Double(BoutonGuide.hauteur), cartes: cartes)
        return avecAide.tient && avecAide.titreDesRepas ? avecAide : DispositionJour(place: place, cartes: cartes)
    }

    @ViewBuilder
    private func liste(_ modele: ModeleRepas, _ defilement: ScrollViewProxy, _ disposition: DispositionJour) -> some View {
        List {
            // Le message de l'administrateur à tous (`annonce`), jusqu'à ce que la personne le ferme.
            if let annonce = application.annonce {
                Section {
                    BandeauAnnonce(annonce: annonce) { withAnimation(.snappy) { application.fermerAnnonce() } }
                        .padding(.top, 8)
                        .ligneDeCartes()
                }
            }
            // La semaine du jour affiché (un anneau par jour), puis le résumé du jour : anneaux, ce qu'il reste, les macros.
            Section {
                SemaineRepas(modele: modele)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            SurLeFond(id: "resume", ecart: disposition.ecart) {
                ResumeRepas(modele: modele, detail: { journee = true }, macro: { application.progresDemande = .repas }, profil: { application.rappelTouche = "profil" })
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { hauteurResume = $0 }
            }
            // Le coach du jour : un conseil d'après la journée, la semaine, les séances et le poids.
            if !constats.isEmpty {
                Section {
                    CarteCoach(constats: constats, dejaEcrit: $coachEcrit, agir: { agirCoach($0, modele) },
                               discuter: application.iaPourTexte ? { hector.ouvrir(application, jour: modele) } : nil)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { hauteurHector = $0 }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .id("coach")
                }
            }
            // Sans conseil du jour, Hector est quand même là pour discuter.
            if constats.isEmpty && application.iaPourTexte {
                Section {
                    CarteHector(discuter: { hector.ouvrir(application, jour: modele) }) {
                        Text(OliveParle.accueil(DiscussionHector.contexte(application, modele), graine: DiscussionHector.graineDuJour(application)))
                            .font(.system(size: 14.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.encre)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { hauteurHector = $0 }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
            // Les pas (la chaussure) et l'eau (la gourde), côte à côte.
            SurLeFond(id: "suivi", ecart: disposition.ecart) {
                CarteEauPas(modele: modele, hauteur: disposition.tuile) { mode in
                    // La pesée est toujours celle d'aujourd'hui : elle ne se propose pas sur un autre jour.
                    if mode != .poids || modele.estAujourdHui { saisie = modele.saisie(mode) }
                }
            }
            // Tes repas du jour : un rond par repas, reliés par un fil qui avance avec les repas notés. Repliés, ils sont tous là.
            let deplie = modele.sections.contains { !$0.aliments.isEmpty && ouverts.contains($0.id) }
            Section {
                VStack(spacing: 0) {
                    FriseJournee(modele: modele, titre: disposition.titreDesRepas, ouverts: ouverts, moment: modele.estAujourdHui ? Calculs.repasDuMoment(heure: Calendar.current.component(.hour, from: application.maintenant)) : nil) { section in
                        if section.aliments.isEmpty {
                            ajout = ModeleAjout(application: application, jour: modele.jour, repas: section.id)
                        } else if ouverts.contains(section.id) {
                            replier(section.id)
                        } else {
                            ouvrir(section.id, defilement)
                        }
                    }
                    // L'aide, dans la même ligne que les repas : entre deux blocs, iOS ajoute un vide que `DispositionJour` ne connaît pas, et la
                    // page défilait de deux points.
                    if !deplie { BoutonGuide(guide: .jour).frame(height: BoutonGuide.hauteur) }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .id("frise")
            }
            // Les repas ouverts, avec leurs aliments : son rond, ou son titre, replie chacun.
            ForEach(modele.sections.filter { !$0.aliments.isEmpty && ouverts.contains($0.id) }) { section in
                    Section {
                        if let donnees = section.photo, let image = UIImage(data: donnees) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(maxWidth: .infinity)
                                .frame(height: 120)
                                .clipped()
                                .overlay(LinearGradient(colors: [.clear, Theme.carte.opacity(0.9)], startPoint: .center, endPoint: .bottom))
                                .listRowInsets(EdgeInsets())
                                .listRowSeparator(.hidden)
                                .accessibilityLabel("Photo du repas")
                        }
                        EnTeteRepas(section: section) {
                            replier(section.id)
                        } ajouter: {
                            ajout = ModeleAjout(application: application, jour: modele.jour, repas: section.id)
                        }
                        ForEach(section.aliments) { aliment in
                            ligne(aliment, modele)
                        }
                    }
            }
            // Un repas ouvert : l'aide attend dessous, à la fin.
            if deplie {
                Section {
                    BoutonGuide(guide: .jour)
                        .frame(height: BoutonGuide.hauteur)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(disposition.ecart)
        .contentMargins(.top, 2, for: .scrollContent)
        .contentMargins(.bottom, 0, for: .scrollContent)
        // Même quand tout tient, la page suit le doigt et revient, comme les autres : c'est ce qui annule l'appui sur le bouton dessous
        // (figée, chaque glissement appuyait sur quelque chose).
        .scrollBounceBehavior(.always)
        // L'en-tête reste en haut : le logo, le palier (les défis de la semaine au lancement, puis rangés dedans), la date d'un autre
        // jour ; « Bonjour » ou « Bonsoir » seulement au démarrage. Pas de barre du système.
        .safeAreaInset(edge: .top, spacing: 0) { SalutDemarrage(ecran: modele) }
        .toolbar(.hidden, for: .navigationBar)
        // Un autre jour : ses repas, repliés.
        .onChange(of: modele.jour) { _, _ in ouverts = [] }
        .animation(.snappy, value: disposition)
        .safeAreaInset(edge: .bottom) {
            if let annulation = modele.annulation {
                HStack(spacing: 12) {
                    Text(annulation.texte).font(.subheadline).lineLimit(1)
                    Spacer()
                    Button("Annuler") {
                        withAnimation { modele.annuler() }
                    }
                    .fontWeight(.semibold)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(.regularMaterial, in: Capsule())
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
                .auDessusDeLaBarreOlive()
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: annulation) {
                    // L'annulation reste proposée quelques secondes, puis s'efface.
                    try? await Task.sleep(for: .seconds(6))
                    if !Task.isCancelled { withAnimation { modele.oublierAnnulation() } }
                }
            }
        }
        .animation(.default, value: modele.annulation)
        // La première journée, guidée : une seule chose à faire, posée au-dessus de la barre.
        .overlay(alignment: .bottom) {
            if let premiersPas = modele.premiersPas, modele.annulation == nil, modele.estAujourdHui, !(application.salutAffiche && demonstration == nil) {
                CartePremiereJournee(prochaine: (demonstration == "premiers-pas" ? premiersPas.vierge : premiersPas).prochaine(heure: Calendar.current.component(.hour, from: application.maintenant)),
                                     faire: { fairePremierPas($0, modele) }, ranger: { withAnimation(.snappy) { modele.masquerPremiersPas() } })
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
                    .auDessusDeLaBarreOlive()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(item: $ajout) { feuille in
            FeuilleAjout(modele: feuille, ecran: modele)
        }
        .sheet(item: $icone) { o in FeuilleIconeAliment(ouverte: o) }
        .sheet(item: $quantite) { fiche in
            FicheQuantite(fiche: fiche, modele: modele)
        }
        .sheet(item: $ingredients) { ouvert in
            FicheIngredients(repas: ouvert.repas, rang: ouvert.rang, modele: modele)
        }
        .sheet(item: $saisie) { rapide in
            FeuilleSaisieRapide(saisie: rapide, modele: modele)
        }
        .sheet(item: $recetteCoach) { r in
            FicheRecette(modele: r.modele) { recetteCoach = nil }
        }
        // Le conseil se recalcule quand les données bougent, et chaque minute (il dépend de l'heure : petit-déjeuner avant 11 h, eau dès 16 h…).
        .task(id: modele.donnees) {
            // Un chiffre vient de changer : le coach attend qu'on ait fini de toucher (« + » plusieurs fois de suite).
            if !constats.isEmpty && jourDuCoach == modele.jour {
                try? await Task.sleep(for: .milliseconds(1500))
                if Task.isCancelled { return }
            }
            jourDuCoach = modele.jour
            constats = modele.constatsCoach()
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                if Task.isCancelled { break }
                application.suivreLeJour()
                constats = modele.constatsCoach()
            }
        }
        // Une feuille ouverte à minuit garde son jour jusqu'à ce qu'on la ferme.
        .onChange(of: ajout != nil || quantite != nil || ingredients != nil || saisie != nil || recetteCoach != nil || journee || hector.ouverte) { _, ouverte in
            modele.feuilleOuverte = ouverte
        }
        .sheet(isPresented: $journee) {
            FeuilleJournee(modele: modele)
        }
        .alert("Hydratation", isPresented: Binding(get: { modele.message != nil }, set: { _ in })) {
            Button("OK", role: .cancel) { modele.oublierMessage() }
        } message: {
            Text(modele.message ?? "")
        }
        .alert("Apple Santé", isPresented: Binding(get: { messageSante != nil }, set: { if !$0 { messageSante = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(messageSante ?? "")
        }
        .sensoryFeedback(.impact(weight: .light), trigger: touches)
    }

    /// Une étape des premiers pas, faite ou non : on va à ce qu'elle décrit.
    private func fairePremierPas(_ cle: String, _ modele: ModeleRepas) {
        switch cle {
        case "repas":
            let heure = Calendar.current.component(.hour, from: application.maintenant)
            ajout = ModeleAjout(application: application, jour: modele.jour, repas: Calculs.repasDuMoment(heure: heure))
        case "pas":
            saisie = modele.saisie(.pas)
        case "sante":
            Task {
                messageSante = await application.activerSante()
                modele.rafraichir()
            }
        case "muscu":
            application.seanceDemandee = "muscu"
        case "cardio":
            application.seanceDemandee = "cardio"
        case "profil":
            application.rappelTouche = "profil"
        default:
            break
        }
    }

    /// Ce que fait chaque bouton du coach.
    private func agirCoach(_ action: ActionCoach, _ modele: ModeleRepas) {
        switch action.geste {
        case .ajouterAuRepas(let repas):
            ajout = ModeleAjout(application: application, jour: modele.jour, repas: repas)
        case .recette(let id, let repas):
            let recettes = ModeleRecettes(application: application, jour: modele.jour, repas: repas)
            recettes.ouvrirFiche(id.chaineJS)
            if recettes.fiche != nil { recetteCoach = RecetteDuCoach(modele: recettes) }
        case .boireEau(let ml):
            modele.ajouterEau(Double(ml))
            touches += 1
        case .apercuProgramme(let id):
            application.seanceDemandee = "programme:" + id.chaineJS
        case .retirerSeanceDuJour:
            ModeleSeancesPrevues(application: application).definirSeanceDuJour(false)
            modele.rafraichir()
        case .voirMuscles:
            application.progresDemande = .force
        case .noterCardio:
            application.seanceDemandee = "cardio"
        case .peser:
            if modele.estAujourdHui { saisie = modele.saisie(.poids) }
        }
    }

    /// Un aliment noté. Le toucher : sa quantité. Glisser : le dupliquer (vers la droite), le retirer (vers la gauche).
    /// Un appui long montre les trois.
    private func ligne(_ aliment: ModeleRepas.Aliment, _ modele: ModeleRepas) -> some View {
        Button {
            // Un aliment venu d'une recette : son poids découle de ses ingrédients, qu'on règle un à un.
            if aliment.ingredients.isEmpty {
                quantite = modele.edition(repas: aliment.repas, rang: aliment.rang)
            } else {
                ingredients = IngredientsOuverts(repas: aliment.repas, rang: aliment.rang)
            }
        } label: {
            LigneAliment(aliment: aliment).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(aliment.ingredients.isEmpty ? "Modifie la quantité" : "Règle le poids des ingrédients")
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                withAnimation { modele.retirer(repas: aliment.repas, rang: aliment.rang) }
            } label: {
                Label("Retirer", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                dupliquer(aliment, modele)
            } label: {
                Label("Dupliquer", systemImage: "plus.square.on.square")
            }
            .tint(Theme.accent)
        }
        .contextMenu {
            if aliment.ingredients.isEmpty {
                Button {
                    quantite = modele.edition(repas: aliment.repas, rang: aliment.rang)
                } label: {
                    Label("Modifier la quantité", systemImage: "scalemass")
                }
            } else {
                Button {
                    ingredients = IngredientsOuverts(repas: aliment.repas, rang: aliment.rang)
                } label: {
                    Label("Régler les ingrédients", systemImage: "list.bullet")
                }
            }
            Menu {
                ForEach(Repas.ordre.filter { $0 != aliment.repas }, id: \.self) { vers in
                    Button {
                        withAnimation { modele.deplacer(repas: aliment.repas, rang: aliment.rang, vers: vers) }
                        touches += 1
                    } label: {
                        Label(Repas.libelles[vers] ?? vers, systemImage: IconeRepas.symbole(vers))
                    }
                }
            } label: {
                Label("Déplacer vers", systemImage: "arrow.turn.up.right")
            }
            Button {
                dupliquer(aliment, modele)
            } label: {
                Label("Dupliquer", systemImage: "plus.square.on.square")
            }
            Button {
                icone = IconeOuverte(nom: aliment.nom)
            } label: {
                Label("Changer l'icône", systemImage: "face.smiling")
            }
            Button(role: .destructive) {
                withAnimation { modele.retirer(repas: aliment.repas, rang: aliment.rang) }
            } label: {
                Label("Retirer", systemImage: "trash")
            }
        }
    }

    /// Un repas touché : ses aliments s'ouvrent sous « Tes repas du jour », qui monte leur faire de la place et reste sous les yeux.
    private func ouvrir(_ repas: String, _ defilement: ScrollViewProxy) {
        withAnimation(.smooth(duration: 0.3)) { _ = ouverts.insert(repas) }
        touches += 1
        Task {
            // La liste pose d'abord la carte.
            try? await Task.sleep(for: .milliseconds(60))
            withAnimation(.smooth(duration: 0.35)) { defilement.scrollTo("frise", anchor: .top) }
        }
    }

    private func replier(_ repas: String) {
        withAnimation(.smooth(duration: 0.3)) { _ = ouverts.remove(repas) }
        touches += 1
    }

    private func dupliquer(_ aliment: ModeleRepas.Aliment, _ modele: ModeleRepas) {
        withAnimation { modele.dupliquer(repas: aliment.repas, rang: aliment.rang) }
        touches += 1
    }
}

/// L'aliment d'une recette dont on règle les ingrédients : son repas et son rang.
struct IngredientsOuverts: Identifiable {
    let repas: String
    let rang: Int
    var id: String { "\(repas)-\(rang)" }
}

struct LigneAliment: View {
    let aliment: ModeleRepas.Aliment

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            PuceAliment(nom: aliment.nom, taille: 40, teinte: aliment.dominante.couleur)
            VStack(alignment: .leading, spacing: 2) {
                Text(aliment.nom)
                    .font(.body.weight(.medium))
                    .lineLimit(2)
                HStack(spacing: 6) {
                    if !aliment.quantite.isEmpty { Text(aliment.quantite) }
                    if !aliment.ingredients.isEmpty {
                        Label("\(aliment.ingredients.count) ingrédient\(aliment.ingredients.count > 1 ? "s" : "")", systemImage: "list.bullet")
                            .labelStyle(.titleAndIcon)
                    }
                }
                .font(.caption)
                .foregroundStyle(Theme.gris)
            }
            Spacer(minLength: 10)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(ModeleRepas.nombre(aliment.kcal))
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                Text("kcal").font(.caption2.weight(.medium)).foregroundStyle(Theme.gris)
            }
        }
        .padding(.vertical, 2)
        // Les traits entre aliments partent du bord des icônes (`border-top` de `.food-item`).
        .alignmentGuide(.listRowSeparatorLeading) { d in d[.leading] }
        .accessibilityElement(children: .combine)
    }
}

extension ResumeWidget {
    /// Les chiffres d'aujourd'hui pour le widget de l'écran d'accueil ; un autre jour affiché ne touche à rien.
    @MainActor
    static func publier(_ modele: ModeleRepas) {
        guard modele.estAujourdHui else { return }
        let r = ResumeWidget(jour: modele.jour, objectif: modele.cibles.cible, mange: modele.totaux.kcal, proteines: modele.totaux.proteines,
                             proteinesObjectif: modele.cibles.proteines, eauBue: modele.eau.bu + EauEnAttente.attente(modele.jour), eauBesoin: modele.eau.besoin, pas: modele.pas.nombre, marge: modele.cibles.marge)
        if r.ecrire() { WidgetCenter.shared.reloadTimelines(ofKind: "resume-jour") }
    }
}
