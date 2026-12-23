import SwiftUI
import WidgetKit
import UIKit
import AskesisCoeur

/// « Repas du jour » : l'objectif, ce qui a été mangé, les quatre repas.
struct EcranRepas: View {
    /// Le + de la barre d'onglets touché (un compteur) : l'ajout du repas du moment s'ouvre.
    var ajoutDemande = 0
    @Environment(Application.self) private var application
    @Environment(\.scenePhase) private var phase
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var modele: ModeleRepas?
    /// La feuille d'ajout, ouverte sur un repas.
    @State private var ajout: ModeleAjout?
    /// Le dernier « + » de la barre déjà suivi : touché d'un autre onglet, il attend que cet écran soit prêt.
    @State private var ajoutServi = 0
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
    /// La conversation avec Olive (gardée tant que l'app est ouverte), et sa feuille.
    @State private var olive: ModeleOlive?
    @State private var oliveOuverte = false
    /// Les repas repliés, gardés sur cet appareil d'un jour à l'autre (`mc_repas_replies`).
    @AppStorage("repas-replies") private var repliesTexte = ""
    /// Les mêmes, dans l'état de l'écran : un changement de réglage gardé ne s'anime pas, celui-ci si (la liste des aliments
    /// s'ouvre et se ferme comme une liste d'iOS).
    @State private var repliesEtat: Set<String>?

    var body: some View {
        NavigationStack {
            Group {
                if let modele {
                    contenu(modele)
                } else {
                    ProgressView()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .task {
            if modele == nil {
                let ecran = ModeleRepas(application: application)
                // Le coach est prêt avant le premier affichage : sa carte ne vient pas pousser le reste après coup.
                constats = ecran.constatsCoach()
                jourDuCoach = ecran.jour
                modele = ecran
                ouvrirLAjoutDemande()
                // Pour les captures : la feuille d'ajout ouverte sur le dîner.
                if ["ajout", "portion", "manuel", "recherche", "trouve", "code", "recherche-code", "recettes", "idees", "fiche-recette", "editeur-recette", "analyse", "analyse-apple", "analyse-saisie"].contains(demonstration ?? "") {
                    ajout = ModeleAjout(application: application, jour: ecran.jour, repas: "dinner")
                }
                // … ou la quantité du premier aliment du déjeuner.
                if demonstration == "quantite" { quantite = ecran.edition(repas: "lunch", rang: 0) }
                // … ou la pesée du jour.
                if demonstration == "pesee" { saisie = ecran.saisie(.poids) }
                if demonstration == "journee" || demonstration == "analyse-journee" { journee = true }
                // … ou la conversation avec Olive, une question déjà posée.
                if demonstration == "olive" || demonstration == "olive-ajout" {
                    ouvrirOlive(ecran)
                    let question = demonstration == "olive" ? "Qu'est-ce que je mange ce soir ?" : "Ajoute les frites que j'ai mangées ce midi"
                    Task {
                        try? await Task.sleep(for: .milliseconds(300))
                        await olive?.envoyer(question)
                    }
                }
                // … ou les astuces, relancées : la première, celle de la semaine.
                if demonstration == "astuces" { application.relancerAstuces() }
                // … ou la carte « Premiers pas », au début.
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
        .onChange(of: ajoutDemande) { _, _ in ouvrirLAjoutDemande() }
        .onAppear(perform: ouvrirLAjoutDemande)
        .onChange(of: phase) { _, nouvelle in
            if nouvelle == .active { modele?.rafraichir() }
            // En quittant l'app : le widget garde les derniers chiffres de la journée.
            if let modele { ResumeWidget.publier(modele) }
        }
    }

    /// Le « + » de la barre : l'ajout au repas du moment.
    private func ouvrirLAjoutDemande() {
        guard let modele, ajoutDemande != ajoutServi else { return }
        ajoutServi = ajoutDemande
        let heure = Calendar.current.component(.hour, from: application.maintenant)
        ajout = ModeleAjout(application: application, jour: modele.jour, repas: Calculs.repasDuMoment(heure: heure))
    }

    @ViewBuilder
    private func contenu(_ modele: ModeleRepas) -> some View {
        ScrollViewReader { defilement in
            liste(modele, defilement)
                .task {
                    // Pour les captures : le bas de l'écran (l'eau, les pas, la pesée), le coach, ou les repas.
                    guard ["suivi", "coach", "repas-liste"].contains(demonstration ?? "") else { return }
                    try? await Task.sleep(for: .milliseconds(demonstration == "suivi" ? 400 : 900))
                    switch demonstration {
                    case "coach": defilement.scrollTo("coach", anchor: .top)
                    case "repas-liste": defilement.scrollTo("frise", anchor: .top)
                    // Au centre : en bas, la barre d'onglets flottante le cacherait.
                    default: defilement.scrollTo("suivi", anchor: .center)
                    }
                }
        }
    }

    @ViewBuilder
    private func liste(_ modele: ModeleRepas, _ defilement: ScrollViewProxy) -> some View {
        // L'astuce de l'écran (une à la fois), une fois le salut du démarrage replié.
        let astuce = application.salutAffiche && demonstration == nil ? nil
            : application.astuce(ecran: "repas", presentes: ["repas-semaine", "repas-bilan", "repas-stats", "repas-plus"])
        let defiler = { defilement.montrerAstuce() }
        List {
            // L'en-tête : le logo, la date et la photo, toujours là ; « Bonjour » ou « Bonsoir » seulement au démarrage, effacé
            // au bout de quelques secondes.
            Section {
                SalutDemarrage(bonjour: application.salutAffiche && (demonstration == nil || demonstration == "salut"),
                               profil: { application.rappelTouche = "profil" })
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .task {
                        // Une capture garde le salut ; l'app l'efface après 5 s.
                        guard demonstration == nil, application.salutAffiche else { return }
                        try? await Task.sleep(for: .seconds(5))
                        withAnimation(.easeInOut(duration: 0.45)) { application.salutAffiche = false }
                    }
            }
            // L'en-tête a ses propres marges (la place du halo de la photo) : l'écart avec la suite reste le même.
            .listSectionSpacing(4)
            // Le message de l'administrateur à tous (`annonce`), jusqu'à ce que la personne le ferme.
            if let annonce = application.annonce {
                Section {
                    BandeauAnnonce(annonce: annonce) { withAnimation(.snappy) { application.fermerAnnonce() } }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }
            // Les premiers pas, tant qu'ils ne sont pas masqués : des étapes qui se cochent toutes seules.
            if let premiersPas = modele.premiersPas {
                Section {
                    CartePremiersPas(premiersPas: premiersPas, masquer: { withAnimation { modele.masquerPremiersPas() } }, faire: { fairePremierPas($0, modele) },
                                     revoirAstuces: { withAnimation(.snappy) { application.relancerAstuces() } })
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }
            // La semaine du jour affiché (un anneau par jour), puis le résumé du jour : anneaux, ce qu'il reste, les macros.
            SectionAstuce(affichee: astuce, id: "repas-semaine", defiler: defiler)
            Section {
                SemaineRepas(modele: modele)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            SectionAstuce(affichee: astuce, id: "repas-bilan", defiler: defiler)
            Section {
                ResumeRepas(modele: modele, detail: { journee = true }, macro: { application.progresDemande = "repas" }, profil: { application.rappelTouche = "profil" })
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            // Le coach du jour : un conseil d'après la journée, la semaine, les séances et le poids.
            if !constats.isEmpty {
                Section {
                    CarteCoach(constats: constats, dejaEcrit: $coachEcrit, agir: { agirCoach($0, modele) },
                               discuter: application.iaPourTexte ? { ouvrirOlive(modele) } : nil)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .id("coach")
                }
            }
            // Sans conseil du jour, Olive est quand même là pour discuter.
            if constats.isEmpty && application.iaPourTexte {
                Section {
                    BulleOlive(pastel: .beurre, humeur: .contente, taille: 66) {
                        Text(OliveParle.accueil(contexteOlive(modele), graine: graineDuJour))
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.encre)
                            .fixedSize(horizontal: false, vertical: true)
                        BoutonDiscuterOlive { ouvrirOlive(modele) }.padding(.top, 6)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
            // Les pas (la chaussure) et l'eau (la gourde), côte à côte.
            SectionAstuce(affichee: astuce, id: "repas-stats", defiler: defiler)
            Section {
                CarteEauPas(modele: modele) { mode in
                    // La pesée est toujours celle d'aujourd'hui : elle ne se propose pas sur un autre jour.
                    if mode != .poids || modele.estAujourdHui { saisie = modele.saisie(mode) }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .id("suivi")
            }
            // Ta journée : un rond par repas, reliés par un fil qui avance avec les repas notés.
            Section {
                FriseJournee(modele: modele, moment: modele.estAujourdHui ? Calculs.repasDuMoment(heure: Calendar.current.component(.hour, from: application.maintenant)) : nil) { section in
                    if section.aliments.isEmpty {
                        ajout = ModeleAjout(application: application, jour: modele.jour, repas: section.id)
                    } else {
                        withAnimation(.snappy) { defilement.scrollTo("repas-" + section.id, anchor: .top) }
                    }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .id("frise")
            }
            SectionAstuce(affichee: astuce, id: "repas-plus", defiler: defiler)
            // Seuls les repas notés ont leur carte : un repas vide s'ajoute depuis son rond, dans « Tes repas du jour » (qui
            // donne aussi ce qu'il conseille de manger) ; une ligne « Ajouter ton… » de plus redirait la même chose.
            ForEach(modele.sections.filter { !$0.aliments.isEmpty }) { section in
                    let replie = replies.contains(section.id)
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
                        EnTeteRepas(section: section, replie: replie) {
                            basculer(section.id)
                        } ajouter: {
                            ajout = ModeleAjout(application: application, jour: modele.jour, repas: section.id)
                        }
                        .id("repas-" + section.id)
                        if !replie {
                            ForEach(section.aliments) { aliment in
                                ligne(aliment, modele)
                            }
                        }
                    }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(14)
        .contentMargins(.top, 0, for: .scrollContent)
        // Pas de barre du haut : la roulette des jours (mois, « Aujourd'hui », jours) fait déjà ce travail ; le témoin de synchro est dans son en-tête.
        .toolbar(.hidden, for: .navigationBar)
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
        .animation(.snappy, value: astuce?.astuce.id)
        // Les astuces relancées (Profil › Aide, carte « Premiers pas ») : la première vient à l'écran.
        .onChange(of: application.astucesRelancees) { _, _ in defilement.montrerAstuce() }
        .sheet(item: $ajout) { feuille in
            FeuilleAjout(modele: feuille, ecran: modele)
        }
        .sheet(item: $icone) { o in FeuilleIconeAliment(ouverte: o) }
        .sheet(isPresented: $oliveOuverte) {
            if let olive { FeuilleOlive(modele: olive) }
        }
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
        .onChange(of: ajout != nil || quantite != nil || ingredients != nil || saisie != nil || recetteCoach != nil || journee || oliveOuverte) { _, ouverte in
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
        .sensoryFeedback(.impact(weight: .light), trigger: touches)
    }

    /// Ce qu'Olive sait de la journée affichée : calories, protéines, repas notés, pas, eau, séance prévue, série de jours.
    private func contexteOlive(_ modele: ModeleRepas) -> OliveParle.Contexte {
        let heure = Calendar.current.component(.hour, from: application.maintenant)
        let serie = application.depot.map { Calculs(coffre: $0.coffre, aujourdHui: application.aujourdHui()).chiffresVitrine().dAffilee } ?? 0
        return OliveParle.Contexte(pseudo: application.pseudo, heure: heure,
                                   kcalMange: modele.totaux.kcal, kcalCible: modele.cibles.cible,
                                   proteinesMange: modele.totaux.proteines, proteinesCible: modele.cibles.proteines,
                                   repasNotes: modele.sections.filter { !$0.aliments.isEmpty }.map(\.titre), repasTotal: modele.sections.count,
                                   pas: modele.pas.nombre, eauBue: modele.eau.bu, eauBesoin: modele.eau.besoin,
                                   seancePrevue: modele.seancePrevueHeros?.moment, serie: serie)
    }

    /// La tournure du salut d'Olive : le jour de l'année (elle change d'un jour à l'autre, pas à chaque ouverture).
    private var graineDuJour: Int { Calendar.current.ordinality(of: .day, in: .year, for: application.maintenant) ?? 0 }

    /// Ouvre la conversation avec Olive ; elle connaît la journée telle qu'elle est maintenant.
    private func ouvrirOlive(_ modele: ModeleRepas) {
        let contexte = contexteOlive(modele)
        if let olive {
            olive.mettreAJour(contexte)
        } else {
            let app = application
            olive = ModeleOlive(contexte: contexte, graine: graineDuJour,
                                ouvrirConversation: { salut, proposer in await app.conversationOlive(contexte, salut: salut, proposer: proposer) },
                                noter: { p in
                                    // Ce qu'Olive a proposé, noté au repas d'aujourd'hui quand on touche « Ajouter ».
                                    guard let depot = app.depot else { return false }
                                    depot.ajouterAliment(p.aliment, jour: app.aujourdHui(), repas: p.repas)
                                    return true
                                }) { consigne in
                try await app.reponseOlive(consigne)
            }
        }
        oliveOuverte = true
    }

    /// Une étape des premiers pas, faite ou non : on va à ce qu'elle décrit.
    private func fairePremierPas(_ cle: String, _ modele: ModeleRepas) {
        switch cle {
        case "repas":
            let heure = Calendar.current.component(.hour, from: application.maintenant)
            ajout = ModeleAjout(application: application, jour: modele.jour, repas: Calculs.repasDuMoment(heure: heure))
        case "pas":
            saisie = modele.saisie(.pas)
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
            application.progresDemande = "muscu"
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

    private var replies: Set<String> { repliesEtat ?? Set(repliesTexte.split(separator: ",").map(String.init)) }

    /// Replie ou déplie un repas (`basculerRepas`).
    private func basculer(_ repas: String) {
        var r = replies
        if r.contains(repas) { r.remove(repas) } else { r.insert(repas) }
        withAnimation(.smooth(duration: 0.3)) { repliesEtat = r }
        repliesTexte = r.sorted().joined(separator: ",")
        touches += 1
    }

    private func dupliquer(_ aliment: ModeleRepas.Aliment, _ modele: ModeleRepas) {
        withAnimation { modele.dupliquer(repas: aliment.repas, rang: aliment.rang) }
        touches += 1
    }
}

/// Ce qu'il reste à manger, ce qui a été mangé, et les protéines, glucides et lipides face à leur objectif.
struct Resume: View {
    let modele: ModeleRepas
    /// Ouvre « Ta journée » : d'où vient l'objectif.
    let detail: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(modele.reste >= 0 ? "Reste" : "Dépassé de")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(ModeleRepas.nombre(abs(modele.reste)))
                            .font(.system(size: 46, weight: .bold, design: .rounded))
                            .contentTransition(.numericText())
                            .foregroundStyle(modele.reste >= 0 ? Theme.encre : Theme.alerte)
                        Text("kcal")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    Text("\(ModeleRepas.nombre(modele.totaux.kcal)) mangées sur \(ModeleRepas.nombre(modele.cibles.cible))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer(minLength: 12)
                Anneau(avancement: modele.avancement, depasse: modele.reste < 0)
                    .frame(width: 72, height: 72)
            }
            .accessibilityElement(children: .combine)

            HStack(spacing: 14) {
                BarreMacro(nom: "Protéines", mange: modele.totaux.proteines, objectif: modele.cibles.proteines, couleur: Theme.proteines)
                BarreMacro(nom: "Glucides", mange: modele.totaux.glucides, objectif: modele.cibles.glucides, couleur: Theme.glucides)
                BarreMacro(nom: "Lipides", mange: modele.totaux.lipides, objectif: modele.cibles.lipides, couleur: Theme.lipides)
            }

            if let prevue = modele.cibles.seancePrevue, modele.cibles.prevueObjectif > 0 {
                Label("Séance prévue\(prevue.programmeNom?.texte.map { " (\($0))" } ?? "") : \(ModeleRepas.nombre(modele.cibles.prevueObjectif)) kcal déjà comptées dans l'objectif.", systemImage: "dumbbell.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Button(action: detail) {
                HStack(spacing: 4) {
                    Text(modele.depense).monospacedDigit()
                    Image(systemName: "chevron.right").font(.caption2.weight(.semibold))
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.accent)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Montre d'où vient l'objectif du jour")
        }
        .padding(18)
        .carteOlive(22)
    }
}

struct Anneau: View {
    let avancement: Double
    let depasse: Bool

    var body: some View {
        ZStack {
            Circle().stroke(Theme.creux, lineWidth: 9)
            Circle()
                .trim(from: 0, to: max(0.001, avancement))
                .stroke(depasse ? Theme.alerte : Theme.accent, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.5), value: avancement)
            Text("\(Int((avancement * 100).rounded()))\u{a0}%")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
        }
        .accessibilityHidden(true)
    }
}

struct BarreMacro: View {
    let nom: String
    let mange: Double
    let objectif: Double
    let couleur: Color

    private var part: Double { objectif > 0 ? min(1, max(0, mange / objectif)) : 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(nom).font(.caption).foregroundStyle(.secondary)
            GeometryReader { geometrie in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.creux)
                    Capsule().fill(couleur).frame(width: max(4, geometrie.size.width * part))
                }
            }
            .frame(height: 6)
            Text("\(ModeleRepas.nombre(mange)) / \(ModeleRepas.nombre(objectif))\u{a0}g")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(nom) : \(ModeleRepas.nombre(mange)) grammes sur \(ModeleRepas.nombre(objectif))")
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
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 10)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(ModeleRepas.nombre(aliment.kcal))
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                Text("kcal").font(.caption2.weight(.medium)).foregroundStyle(.secondary)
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
                             proteinesObjectif: modele.cibles.proteines, eauBue: modele.eau.bu, eauBesoin: modele.eau.besoin, pas: modele.pas.nombre)
        if r.ecrire() { WidgetCenter.shared.reloadTimelines(ofKind: "resume-jour") }
    }
}
