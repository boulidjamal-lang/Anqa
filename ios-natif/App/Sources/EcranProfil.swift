import SwiftUI
import AskesisCoeur
import UniformTypeIdentifiers

/// « Mon profil », ouvert par le rond en haut à droite des onglets : toi d'abord (vitrine, objectif, corps, jours de séance ; les badges sont sous le palier de l'écran du jour), puis une seule
/// section de réglages qui ouvre une page par sujet (rappels, santé, IA, affichage, compte).
struct EcranProfil: View {
    private enum Champ: Hashable {
        case age, taille
    }

    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    @Environment(\.dismiss) private var fermer
    /// Ouvert pour changer d'objectif (le conseil de Progrès) : il vient à l'écran.
    var surObjectif = false
    @State private var modele: ModeleProfil?
    /// Les jours de séance et le programme de chacun.
    @State private var seances: ModeleSeancesPrevues?
    @State private var administration = false
    /// La page de réglages ouverte (« rappels », « sante », « ia », « affichage », « compte »).
    @State private var chemin: [String] = []
    @FocusState private var champ: Champ?

    var body: some View {
        NavigationStack(path: $chemin) {
            ScrollViewReader { proxy in
            // Les astuces de l'écran : l'objectif, puis les réglages plus bas.
            let astuce = application.astuce(ecran: "reglages", presentes: modele != nil ? ["profil-objectif", "profil-reglages"] : ["profil-reglages"])
            let defiler = { proxy.montrerAstuce() }
            List {
                SectionVitrineProfil()
                // Seulement pour le compte que le serveur reconnaît comme administrateur.
                if application.estAdmin {
                    Section {
                        Button { administration = true } label: {
                            LigneVers(symbole: "crown.fill", titre: "Administration", precision: "Comptes, contenu, erreurs, outils")
                        }
                    }
                }
                if let modele {
                    SectionAstuce(affichee: astuce, id: "profil-objectif", defiler: defiler)
                    objectif(modele)
                    corps(modele)
                }
                if let seances { SectionsJoursDeSeance(modele: seances) }
                SectionAstuce(affichee: astuce, id: "profil-reglages", defiler: defiler)
                reglages
            }
            .fondOlive()
            .navigationDestination(for: String.self) { page in PageReglages(page: page) }
            .navigationTitle("Mon profil")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { fermer() }.fontWeight(.semibold) }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { champ = nil }.fontWeight(.semibold)
                }
            }
            .animation(.snappy, value: astuce?.astuce.id)
            .task {
                guard surObjectif else { return }
                try? await Task.sleep(for: .milliseconds(450))
                withAnimation(.smooth) { proxy.scrollTo("objectif", anchor: .center) }
            }
            // Les captures de l'écran : les astuces relancées, la première à l'écran.
            .task {
                guard demonstration == "astuces-profil" else { return }
                application.relancerAstuces(ouvrir: false)
                try? await Task.sleep(for: .milliseconds(500))
                proxy.scrollTo("astuce", anchor: .center)
            }
            // Les captures de l'écran : la liste défilée jusqu'à la section de l'IA.
            .task {
                // Le bas de la liste.
                if demonstration == "profil-bas" {
                    // En plusieurs fois : au premier saut, la liste estime mal la hauteur des lignes qu'elle n'a pas encore vues.
                    for _ in 0..<4 {
                        try? await Task.sleep(for: .milliseconds(350))
                        proxy.scrollTo("fin-profil", anchor: .top)
                    }
                    return
                }
                if demonstration == "seances-prevues" {
                    for _ in 0..<3 {
                        try? await Task.sleep(for: .milliseconds(350))
                        proxy.scrollTo("section-seances", anchor: .center)
                    }
                    return
                }
                if ["profil-ia", "ia-serveur", "ia-absente"].contains(demonstration ?? "") {
                    try? await Task.sleep(for: .milliseconds(400))
                    chemin = ["ia"]
                }
            }
            }
        }
        .fullScreenCover(isPresented: $administration) { EcranAdmin() }
        .task {
            if modele == nil { modele = ModeleProfil(application: application) }
            if seances == nil { seances = ModeleSeancesPrevues(application: application) }
        }
        // Ce qui arrive d'un autre appareil se voit ici — sauf dans un champ en cours de saisie.
        .onChange(of: application.version) { _, _ in
            if champ == nil { modele?.rafraichir() }
            seances?.relire()
        }
        // L'âge et la taille s'enregistrent quand on quitte leur champ.
        .onChange(of: champ) { ancien, _ in
            if ancien != nil { modele?.enregistrerCorps() }
        }
        .onDisappear { modele?.enregistrerCorps() }
    }

    /// Une seule section pour tous les réglages, une page par sujet (ceux de la musculation sont dans l'onglet Séance).
    private var reglages: some View {
        Section {
            NavigationLink(value: "rappels") {
                LibelleReglage(symbole: "bell.fill", titre: "Rappels",
                               precision: application.notificationsCoupees || SuiviNotifications.partage.etat.autorisation == .refusee ? "Notifications coupées sur cet iPhone" : "Repas, eau, pesée, séance")
            }
            NavigationLink(value: "sante") {
                LibelleReglage(symbole: "heart.fill", titre: "Santé et appareils",
                               precision: (application.santeConnectee ? "Apple Santé connecté" : "Apple Santé") + (application.withingsVisible ? (application.withingsConnecte ? " · balance reliée" : " · balance") : ""))
            }
            NavigationLink(value: "ia") {
                LibelleReglage(symbole: "sparkles", titre: "Intelligence artificielle",
                               precision: application.iaEnLigneCoupee
                                   ? (application.etatIAIphone.map { $0.appareil ? $0.nom + ", sur ton iPhone" : nil } ?? nil) ?? "Pas d'IA sur cet iPhone"
                                   : (application.etatIAIphone == nil ? MoteurIA.gemini.nom : application.moteurIAChoisi.nom))
            }
            NavigationLink(value: "affichage") {
                LibelleReglage(symbole: "circle.lefthalf.filled", titre: "Affichage et aide", precision: "Thème, astuces, premiers pas")
            }
            NavigationLink(value: "compte") {
                LibelleReglage(symbole: "person.crop.circle.fill", titre: "Compte",
                               precision: (application.pseudo.map { "@" + $0 + " · " } ?? "") + "synchronisation, déconnexion")
            }
            .id("fin-profil")
        } header: {
            Text("Réglages")
        }
    }

    /// L'objectif (il vaut à partir d'aujourd'hui) et son ajustement d'après la balance.
    private func objectif(_ modele: ModeleProfil) -> some View {
        Section {
            Picker(selection: Binding(get: { modele.fiche.objectif }, set: { modele.choisirObjectif($0) })) {
                ForEach(FicheProfil.objectifs) { choix in
                    Text(choix.nom).tag(choix.id)
                }
            } label: {
                LibelleReglage(symbole: "target", titre: "Objectif actuel")
            }
            .id("objectif")
            Toggle(isOn: Binding(get: { modele.fiche.suitLaBalance }, set: { modele.suivreLaBalance($0) })) {
                LibelleReglage(symbole: "scalemass.fill", titre: "Ajuster mon objectif d'après ma balance")
            }
            .disabled(!modele.fiche.balanceReglable)
        } header: {
            Text("Objectif")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                if let deficit = modele.fiche.noteDeficit { Text(deficit) }
                Text(modele.fiche.noteBalance)
                if modele.fiche.objectif == "recomposition" {
                    Text(FicheProfil.noteRecomposition)
                }
                Text(FicheProfil.noteObjectif)
            }
        }
    }

    /// Ce qui sert aux calculs : le sexe, l'âge, la taille.
    private func corps(_ modele: ModeleProfil) -> some View {
        Section {
            Picker(selection: Binding(get: { modele.fiche.sexe }, set: { modele.choisirSexe($0) })) {
                Text("Homme").tag("m")
                Text("Femme").tag("f")
            } label: {
                LibelleReglage(symbole: "figure.stand", titre: "Sexe")
            }
            HStack {
                LibelleReglage(symbole: "calendar", titre: "Âge")
                Spacer()
                TextField("25", text: Binding(get: { modele.age }, set: { modele.age = $0 }))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 90)
                    .focused($champ, equals: .age)
                    .accessibilityLabel("Âge")
                Text("ans").foregroundStyle(Theme.gris).frame(width: 34, alignment: .leading)
            }
            HStack {
                LibelleReglage(symbole: "ruler.fill", titre: "Taille")
                Spacer()
                TextField("175", text: Binding(get: { modele.taille }, set: { modele.taille = $0 }))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 90)
                    .focused($champ, equals: .taille)
                    .accessibilityLabel("Taille en centimètres")
                Text("cm").foregroundStyle(Theme.gris).frame(width: 34, alignment: .leading)
            }
        } header: {
            Text("Mon corps")
        } footer: {
            Text("Ils servent à calculer ta dépense, ton objectif et ton besoin en eau.")
        }
    }
}

/// Un rappel : son interrupteur, et son heure quand elle se choisit.
private struct LigneRappel: View {
    let sorte: ReglagesRappels.Sorte
    let message: (String) -> Void
    @Environment(Application.self) private var application

    private var reglage: ReglagesRappels.Reglage { application.reglagesRappels[sorte] }

    /// La tuile de chaque rappel.
    private var icone: (symbole: String, ton: TonIcone) {
        switch sorte {
        case .proteines: return ("fork.knife", .neutre)
        case .seance: return ("dumbbell.fill", .neutre)
        case .avant: return ("clock.fill", .neutre)
        case .pesee: return ("scalemass.fill", .neutre)
        case .eau: return ("drop.fill", .eau)
        case .serie: return ("flame.fill", .neutre)
        case .defi: return ("trophy.fill", .neutre)
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            LibelleReglage(symbole: icone.symbole, ton: icone.ton, titre: sorte.titre, precision: sorte.precision)
            Spacer(minLength: 8)
            if sorte.heureParDefaut != nil {
                DatePicker("Heure du rappel : \(sorte.titre)", selection: Binding(get: { date(reglage.heure ?? sorte.heureParDefaut ?? "18:00") }, set: { choisir(heure: $0) }), displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .disabled(!reglage.on)
            }
            Toggle("Rappel : \(sorte.titre)", isOn: Binding(get: { reglage.on }, set: { basculer($0) }))
                .labelsHidden()
        }
    }

    private func date(_ hhmm: String) -> Date {
        let p = hhmm.split(separator: ":").compactMap { Int($0) }
        return Calendar.current.date(bySettingHour: p.first ?? 18, minute: p.count > 1 ? p[1] : 0, second: 0, of: Date()) ?? Date()
    }

    private func choisir(heure d: Date) {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        let texte = String(format: "%02d:%02d", c.hour ?? 18, c.minute ?? 0)
        Task { if let m = await application.changerRappel(sorte, on: reglage.on, heure: texte) { message(m) } }
    }

    private func basculer(_ on: Bool) {
        Task { if let m = await application.changerRappel(sorte, on: on) { message(m) } }
    }
}

extension EcranProfil {
    /// Où Apple Intelligence lit : sur les serveurs privés d'Apple quand ils répondent, sinon sur l'iPhone.
    static func texteApple(_ etat: EtatMoteurLocal) -> String {
        if etat.serveur {
            return etat.vision ? "Le texte et les photos se lisent sur les serveurs privés d'Apple : rien n'y est gardé."
                               : "Le texte se lit sur les serveurs privés d'Apple : rien n'y est gardé."
        }
        return etat.vision ? "Sur ton iPhone : le texte et les photos se lisent sans réseau, rien ne part sur internet."
                           : "Sur ton iPhone : le texte se lit sans réseau, rien ne part sur internet. Les photos viendront avec iOS 27."
    }

    /// « 1 novembre 2026 » : la date d'un accord, écrite comme sur le site.
    static func dateLongue(_ iso: String) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let g = ISO8601DateFormatter()
        guard let d = f.date(from: iso) ?? g.date(from: iso) else { return iso }
        let ecrit = DateFormatter()
        ecrit.locale = Locale(identifier: "fr_FR")
        ecrit.dateFormat = "d MMMM yyyy"
        return ecrit.string(from: d)
    }
}

/// « Exporter mes données » : le fichier est fabriqué au moment du partage (`Application.exportDonnees`).
private struct ExportAskesis: Transferable {
    let nom: String
    let application: Application

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { e in
            let donnees = await MainActor.run { e.application.exportDonnees() } ?? Data()
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(e.nom)
            try donnees.write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}

/// « Signaler un problème » : quelques mots, envoyés à l'équipe (Administration › Erreurs).
private struct FeuilleSignalement: View {
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @State private var texte = ""
    @State private var envoi = false
    @State private var erreur: String?
    @State private var envoye = false
    @FocusState private var champ: Bool

    var body: some View {
        NavigationStack {
            Form {
                if envoye {
                    Section {
                        Label("Merci ! Ton message est bien parti.", systemImage: "checkmark.circle.fill").foregroundStyle(Theme.encre)
                    }
                } else {
                    Section {
                        TextField("Ce qui ne va pas, ou ce que tu aimerais…", text: $texte, axis: .vertical)
                            .lineLimit(4...10)
                            .focused($champ)
                    } footer: {
                        Text("L'écran, la version de l'app et le modèle d'iPhone partent avec ton message, rien d'autre.")
                    }
                    if let erreur {
                        Section { Text(erreur).foregroundStyle(Theme.alerte) }
                    }
                }
            }
            .navigationTitle("Signaler")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { BoutonAnnuler(titre: envoye ? "Fermer" : "Annuler") }
                if !envoye {
                    ToolbarItem(placement: .confirmationAction) {
                        if envoi { ProgressView() } else {
                            Button("Envoyer") {
                                envoi = true
                                Task {
                                    erreur = await application.signalerProbleme(texte, ecran: "moi")
                                    envoi = false
                                    if erreur == nil { envoye = true; champ = false }
                                }
                            }
                            .fontWeight(.semibold)
                            .disabled(texte.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                }
            }
            .onAppear { champ = true }
        }
        .gardeLaSaisie(!envoye && !texte.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, question: "Abandonner ton message ?", detail: "Il n'est pas encore parti.")
        .presentationDetents([.medium, .large])
    }
}

/// Une page de réglages du profil.
private struct PageReglages: View {
    let page: String

    var body: some View {
        switch page {
        case "rappels": PageRappels()
        case "sante": PageSante()
        case "ia": PageIA()
        case "affichage": PageAffichage()
        case "sources": PageSources()
        default: PageCompte()
        }
    }
}

/// Les rappels : repas, eau, pesée, séance.
private struct PageRappels: View {
    @Environment(Application.self) private var application
    @State private var messageRappel: String?
    private var coupees: Bool { application.notificationsCoupees || SuiviNotifications.partage.etat.autorisation == .refusee }

    var body: some View {
        List {
            Section {
                ForEach(ReglagesRappels.Sorte.allCases, id: \.self) { sorte in
                    LigneRappel(sorte: sorte) { message in messageRappel = message }
                }
            } footer: {
                if coupees {
                    Text("Les notifications sont coupées pour Askēsis sur cet iPhone : aucun rappel ne sonnera. Active-les dans Réglages › Askēsis › Notifications.").foregroundStyle(Theme.alerte)
                } else {
                    Text("Des notifications pour les 7 prochains jours, refaites à chaque repas noté : un rappel devenu inutile disparaît.")
                }
            }
            if coupees {
                Section { Button("Ouvrir les réglages de l'iPhone") { SuiviNotifications.partage.ouvrirReglages() } }
            }
        }
        .task { await SuiviNotifications.partage.relire() }
        .navigationTitle("Rappels")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Rappels", isPresented: Binding(get: { messageRappel != nil }, set: { if !$0 { messageRappel = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(messageRappel ?? "")
        }
    }
}

/// Apple Santé et la balance Withings.
private struct PageSante: View {
    @Environment(Application.self) private var application
    @State private var messageSante: String?
    @State private var messageBalance: String?
    @State private var balanceEnCours = false
    @State private var deconnexionBalance = false
    @State private var santeEnCours = false

    var body: some View {
        List {
            Section {
                HStack {
                    LibelleReglage(symbole: "heart.fill", titre: "Apple Santé",
                                   precision: application.santeConnectee ? "Relié" : "Pas, poids et séances de sport")
                    Spacer()
                    if santeEnCours {
                        ProgressView()
                    } else if application.santeConnectee {
                        Button("Déconnecter") { application.desactiverSante() }.buttonStyle(.bordered)
                    } else {
                        Button("Connecter") {
                            santeEnCours = true
                            Task {
                                messageSante = await application.activerSante()
                                santeEnCours = false
                            }
                        }
                        .buttonStyle(.petit)
                    }
                }
                // Reliée avant que l'app ne sache lire les séances : il reste une autorisation à donner.
                if application.seancesSanteAAutoriser {
                    HStack {
                        LibelleReglage(symbole: "figure.run", titre: "Séances de sport", precision: "De ta montre, de Strava…")
                        Spacer()
                        Button("Autoriser") { Task { await application.autoriserSeancesSante() } }.buttonStyle(.petit)
                    }
                }
            } header: {
                Text("Santé")
            } footer: {
                Text("Tes pas, tes pesées, ta masse grasse et tes séances de cardio (montre, Strava…) arrivent tout seuls. La marche compte déjà dans tes pas, et tes séances de musculation se notent ici. Une saisie plus haute n'est jamais écrasée, un jour déjà pesé garde sa pesée.")
            }
            if application.withingsVisible {
                Section {
                    HStack {
                        LibelleReglage(symbole: "scalemass.fill", titre: "Balance Withings",
                                       precision: application.withingsConnecte ? "Reliée — poids et composition" : "Pas encore reliée")
                        Spacer()
                        if balanceEnCours { ProgressView() }
                        else if application.withingsConnecte {
                            Button("Importer") {
                                balanceEnCours = true
                                Task { messageBalance = await application.importerMaintenantWithings(); balanceEnCours = false }
                            }.buttonStyle(.bordered)
                        }
                    }
                    if application.withingsConnecte {
                        Button("Déconnecter la balance", role: .destructive) { deconnexionBalance = true }
                    }
                } header: {
                    Text("Balance")
                } footer: {
                    Text(application.withingsConnecte
                         ? "Tes pesées des 90 derniers jours arrivent toutes seules (poids, masse grasse, muscle, os, eau). Un jour déjà pesé garde sa pesée."
                         : "Relie ta balance une fois depuis le site (Réglages › Balance Withings) : elle se synchronise ensuite ici.")
                }
            }
        }
        .navigationTitle("Santé et appareils")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Balance Withings", isPresented: Binding(get: { messageBalance != nil }, set: { if !$0 { messageBalance = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(messageBalance ?? "") }
        .confirmationDialog("Déconnecter ta balance ?", isPresented: $deconnexionBalance, titleVisibility: .visible) {
            Button("Déconnecter", role: .destructive) { Task { await application.deconnecterWithings() } }
            Button("Annuler", role: .cancel) {}
        } message: { Text("Tes pesées déjà importées restent. Tu pourras la relier à nouveau depuis le site.") }
        .alert("Apple Santé", isPresented: Binding(get: { messageSante != nil }, set: { if !$0 { messageSante = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(messageSante ?? "")
        }
    }
}

/// Le moteur de l'IA, les serveurs privés d'Apple, l'accord pour l'IA en ligne.
private struct PageIA: View {
    @Environment(Application.self) private var application
    @State private var supprimerGemma = false
    /// Le modèle de l'iPhone choisi (`MoteurIPhone.choix`) ; vide : pas encore choisi.
    @AppStorage(MoteurIPhone.cleChoix) private var choixModele = ""

    var body: some View {
        List {
            if application.iaEnLigneCoupee {
                surLIphone
            } else {
                moteurs
            }
        }
        .navigationTitle("Intelligence artificielle")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// L'IA en ligne coupée : seule l'IA de l'iPhone répond — Apple Intelligence ou Gemma, au choix.
    @ViewBuilder
    private var surLIphone: some View {
        let iphone = application.etatIAIphone
        let gemmaChoisi = (choixModele.isEmpty ? MoteurIPhone.choix : choixModele) == "gemma"
        Section {
            Picker("Modèle", selection: Binding(get: { gemmaChoisi ? "gemma" : "apple" }, set: { choix in
                choixModele = choix
                Task { await application.majMoteurIA() }
            })) {
                Text("Apple Intelligence").tag("apple")
                Text("Gemma").tag("gemma")
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("Modèle de l'intelligence artificielle")
            if !gemmaChoisi {
                if MoteurApple.pret, let iphone, iphone.nom != MoteurGemma.nom {
                    LibelleReglage(symbole: "sparkles", titre: "Apple Intelligence", precision: EcranProfil.texteApple(iphone))
                    serveursApple
                } else {
                    LibelleReglage(symbole: "sparkles", titre: "Apple Intelligence",
                                   precision: (iphone.map { $0.raison.isEmpty ? EtatMoteurLocal.absent.raison : $0.raison } ?? EtatMoteurLocal.absent.raison)
                                   + (MoteurGemma.pret ? ". Gemma répond à sa place." : ". Choisis Gemma pour avoir une IA sur cet iPhone."))
                }
            }
        } header: {
            Text("Sur ton iPhone")
        } footer: {
            Text("L'IA en ligne (Gemini) est coupée pour l'instant : rien ne part chez Google.")
        }
        .id("section-ia")
        if gemmaChoisi { sectionGemma }
    }

    /// Gemma 4 E2B : le modèle gratuit à télécharger une fois ; tant qu'il ne l'est pas, Apple Intelligence répond (si elle est là).
    private var sectionGemma: some View {
        let gemma = TelechargementGemma.partage
        let _ = gemma.version
        return Section {
            if gemma.enCours {
                VStack(alignment: .leading, spacing: 8) {
                    LibelleReglage(symbole: "arrow.down.circle.fill", titre: "Téléchargement de Gemma…",
                                   precision: "\(Int(gemma.progression * 100)) % sur \(TelechargementGemma.taille) · garde l'app ouverte")
                    ProgressView(value: gemma.progression).tint(Theme.olive)
                }
            } else if TelechargementGemma.telecharge {
                LibelleReglage(symbole: "cpu.fill", titre: "Gemma 4 E2B",
                               precision: "Téléchargé : répond sans réseau, lit les photos et discute avec Hector.")
                if TelechargementGemma.nouvelleVersion {
                    Button { gemma.telecharger(application) } label: {
                        LigneVers(symbole: "arrow.down.circle.fill", titre: "Mettre à jour Gemma (\(TelechargementGemma.taille))",
                                  precision: "Une version qui lit mieux les repas. En Wi-Fi de préférence ; l'actuelle répond en attendant.")
                    }
                }
                Button(role: .destructive) { supprimerGemma = true } label: {
                    Text("Supprimer le modèle (\(TelechargementGemma.taille))")
                }
            } else if !TelechargementGemma.possible {
                LibelleReglage(symbole: "cpu.fill", titre: "Gemma 4 E2B",
                               precision: "Cet iPhone n'a pas assez de mémoire (6 Go nécessaires, iPhone 12 Pro ou plus récent). Sans IA, le reste de l'app marche : recherche, code-barres, ajout à la main.")
            } else {
                Button { gemma.telecharger(application) } label: {
                    LigneVers(symbole: "arrow.down.circle.fill", titre: "Télécharger Gemma (\(TelechargementGemma.taille))",
                              precision: "Une fois, en Wi-Fi de préférence. Ensuite tout se fait sans réseau.")
                }
            }
            if let erreur = gemma.erreur {
                Text(erreur).font(.footnote).foregroundStyle(Theme.alerte)
            }
        } header: {
            Text("Gemma, l'IA à télécharger")
        } footer: {
            Text("Un modèle gratuit de Google qui tourne sur ton iPhone : rien n'est envoyé. Plus lent qu'Apple Intelligence et moins précis sur les quantités : vérifie avant d'ajouter."
                 + (TelechargementGemma.telecharge || !MoteurApple.pret ? "" : " Tant qu'il n'est pas téléchargé, Apple Intelligence répond."))
        }
        .confirmationDialog("Supprimer Gemma de cet iPhone ?", isPresented: $supprimerGemma, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) { gemma.supprimer(application) }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Tu pourras le retélécharger ici.")
        }
    }

    /// Le modèle des serveurs privés d'Apple (iOS 27, avec l'autorisation d'Apple) : allumé tant qu'on ne l'éteint pas,
    /// coupé après une fermeture de l'app pendant une de ses réponses.
    @ViewBuilder
    private var serveursApple: some View {
        if application.moteurIAChoisi == .apple, let serveur = ServeurApple.etat() {
            Toggle(isOn: Binding(get: { serveur.choisi }, set: { oui in
                ServeurApple.choisir(oui)
                Task { await application.majMoteurIA() }
            })) {
                LibelleReglage(symbole: "lock.icloud.fill", titre: "Serveurs privés d'Apple", precision: serveur.texte)
            }
        }
    }

    /// Apple Intelligence ou l'IA en ligne, au choix.
    private var moteurs: some View {
            Section {
                if let iphone = application.etatIAIphone {
                    Picker("Moteur", selection: Binding(get: { application.moteurIAChoisi }, set: { application.choisirMoteurIA($0) })) {
                        Text("Apple Intelligence").tag(MoteurIA.apple)
                        Text("IA en ligne").tag(MoteurIA.gemini)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("Moteur de l'intelligence artificielle")
                    if iphone.appareil {
                        Text(application.moteurIAChoisi == .apple
                             ? EcranProfil.texteApple(iphone)
                             : "L'IA en ligne (Gemini) lit aussi les photos ; elle te demande ton accord avant le premier envoi.")
                            .font(.footnote).foregroundStyle(Theme.gris)
                    } else {
                        Text(iphone.raison + " : l'IA en ligne répond à sa place.").font(.footnote).foregroundStyle(Theme.alerte)
                    }
                    serveursApple
                }
                if let accord = application.accordIADonne {
                    LabeledContent {
                        Button("Retirer") { application.retirerAccordIA() }
                    } label: {
                        LibelleReglage(symbole: "hand.raised.fill", titre: "Partage avec l'IA (Gemini)", precision: "Accepté le \(EcranProfil.dateLongue(accord))")
                    }
                } else {
                    LibelleReglage(symbole: "hand.raised.fill", titre: "Partage avec l'IA (Gemini)", precision: "Askēsis te demandera ton accord avant le premier envoi.")
                }
            } header: {
                Text("Moteur")
            } footer: {
                Text("Seuls la photo ou la description d'un repas partent chez Google, jamais ton nom ni ton email.")
            }
            .id("section-ia")
    }
}

/// Le thème, et de quoi revoir les astuces et les premiers pas.
private struct PageAffichage: View {
    @Environment(Application.self) private var application
    @AppStorage(ThemeChoisi.cle) private var theme = "auto"
    @State private var signalement = false

    var body: some View {
        List {
            Section {
                LabeledContent {
                    Picker("Thème", selection: $theme) {
                        Text("Clair").tag("clair")
                        Text("Sombre").tag("sombre")
                        Text("Auto").tag("auto")
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 210)
                    .accessibilityHint("Auto suit le réglage clair ou sombre de l'iPhone")
                } label: {
                    LibelleReglage(symbole: "circle.lefthalf.filled", titre: "Thème")
                }
            } header: {
                Text("Affichage")
            } footer: {
                Text("Auto suit le réglage clair ou sombre de l'iPhone.")
            }
            Section {
                Button {
                    application.relancerAstuces()
                } label: {
                    LigneVers(symbole: "lightbulb.fill", titre: "Revoir les astuces", precision: "Elles réapparaissent dans chaque écran, musculation comprise")
                }
                Button {
                    application.reafficherPremiersPas()
                    application.rappelTouche = "repas"
                } label: {
                    LigneVers(symbole: "flag.fill", titre: "Revoir les premiers pas", precision: "Les étapes pour bien démarrer, en haut de Jour")
                }
                NavigationLink(value: "sources") {
                    LibelleReglage(symbole: "text.book.closed.fill", titre: "D'où viennent les calculs", precision: "Les études derrière les calories, les protéines, l'eau…")
                }
                Button { signalement = true } label: {
                    LigneVers(symbole: "exclamationmark.bubble.fill", titre: "Signaler un problème", precision: "Un bug, une idée : décris-le, il arrive à l'équipe")
                }
            } header: {
                Text("Aide")
            }
        }
        .navigationTitle("Affichage et aide")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $signalement) { FeuilleSignalement() }
    }
}

/// Le compte : adresse, nom d'utilisateur, mot de passe, synchronisation, déconnexion, suppression, version.
private struct PageCompte: View {
    @Environment(Application.self) private var application
    @State private var confirmation = false
    @State private var feuillePseudo = false
    @State private var feuilleMotDePasse = false
    @State private var suppression = false
    @State private var suppressionEnCours = false
    @State private var echecSuppression: String?

    private var etat: (symbole: String, texte: String) {
        switch application.synchro {
        case .aJour: return ("checkmark.icloud", "Tout est enregistré sur ton compte.")
        case .enCours: return ("arrow.triangle.2.circlepath.icloud", "Synchronisation en cours…")
        case .enAttente: return ("icloud.slash", "Hors ligne : ce que tu notes reste sur cet iPhone et partira au retour du réseau.")
        case .erreur(let message): return ("exclamationmark.icloud", message)
        }
    }

    var body: some View {
        List {
            Section {
                LabeledContent {
                    Text(application.email).lineLimit(1).truncationMode(.middle)
                } label: {
                    LibelleReglage(symbole: "envelope.fill", titre: "Adresse")
                }
                if application.pseudoIndisponible {
                    LabeledContent {
                        Text("—")
                    } label: {
                        LibelleReglage(symbole: "at", titre: "Nom d'utilisateur")
                    }
                } else {
                    Button { feuillePseudo = true } label: {
                        LabeledContent {
                            Text(application.pseudo.map { "@" + $0 } ?? "Pas encore choisi")
                        } label: {
                            LibelleReglage(symbole: "at", titre: "Nom d'utilisateur")
                        }
                    }
                    .foregroundStyle(Theme.encre)
                }
                Button { feuilleMotDePasse = true } label: {
                    LigneVers(symbole: "key.fill", titre: "Changer mon mot de passe")
                }
            } header: {
                Text("Identifiants")
            } footer: {
                if application.pseudoIndisponible { Text(Messages.sqlAbsent) }
            }
            Section("Synchronisation") {
                HStack(spacing: 12) {
                    TuileIcone(symbole: etat.symbole, ton: { () -> TonIcone in if case .erreur = application.synchro { return .danger } else { return .neutre } }())
                    Text(etat.texte)
                }
                if let erreur = application.erreurStockage {
                    HStack(spacing: 12) {
                        TuileIcone(symbole: "externaldrive.badge.exclamationmark", ton: .danger)
                        Text("L'enregistrement sur cet iPhone a échoué : \(erreur)").foregroundStyle(Theme.alerte)
                    }
                }
                Button {
                    Task { await application.synchroniser(.manuel) }
                } label: {
                    HStack(spacing: 12) {
                        TuileIcone(symbole: "arrow.triangle.2.circlepath")
                        Text("Synchroniser maintenant")
                    }
                }
                .disabled(application.synchro == .enCours)
            }
            Section {
                Button(role: .destructive) { confirmation = true } label: {
                    HStack(spacing: 12) {
                        TuileIcone(symbole: "rectangle.portrait.and.arrow.right", ton: .danger)
                        Text("Se déconnecter")
                    }
                }
            } footer: {
                Text("Ce que tu as noté reste gardé sur cet iPhone pour ce compte.")
            }
            Section {
                ShareLink(item: ExportAskesis(nom: application.nomExport, application: application),
                          preview: SharePreview(application.nomExport, image: Image(systemName: "doc.text"))) {
                    LigneVers(symbole: "square.and.arrow.up.fill", titre: "Exporter mes données",
                              precision: "Profil, repas, eau, pesées, programmes et séances, en un fichier")
                }
            } footer: {
                Text("Un fichier JSON à garder ou à ouvrir ailleurs. Il contient tes données : partage-le seulement avec qui tu veux.")
            }
            Section {
                Button(role: .destructive) { suppression = true } label: {
                    HStack(spacing: 12) {
                        TuileIcone(symbole: "trash.fill", ton: .danger)
                        Text("Supprimer mon compte")
                    }
                }
                .disabled(suppressionEnCours)
            } footer: {
                Text("Efface pour de bon ton compte et toutes tes données, sur tous tes appareils.")
            }
            Section {
                LabeledContent {
                    Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                } label: {
                    LibelleReglage(symbole: "info", titre: "Version")
                }
            } footer: {
                Text("Tes données sont aussi sur le site d'Askēsis, avec le même compte.")
            }
        }
        .navigationTitle("Compte")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Se déconnecter de ce compte ?", isPresented: $confirmation, titleVisibility: .visible) {
            Button("Se déconnecter", role: .destructive) {
                Task { await application.deconnecter() }
            }
            Button("Annuler", role: .cancel) {}
        }
        .confirmationDialog("Supprimer ton compte ?", isPresented: $suppression, titleVisibility: .visible) {
            Button("Supprimer définitivement", role: .destructive) {
                suppressionEnCours = true
                Task {
                    echecSuppression = await application.supprimerMonCompte()
                    suppressionEnCours = false
                }
            }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text(Application.avertissementSuppression)
        }
        .alert("Suppression impossible", isPresented: Binding(get: { echecSuppression != nil }, set: { if !$0 { echecSuppression = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(echecSuppression ?? "")
        }
        .sheet(isPresented: $feuillePseudo) { FeuillePseudo() }
        .sheet(isPresented: $feuilleMotDePasse) { FeuilleMotDePasse() }
    }
}
