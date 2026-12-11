import SwiftUI
import AskesisCoeur

/// Le profil : l'objectif et ce qui sert aux calculs (sexe, âge, taille), puis le compte, l'état de la
/// synchronisation et la déconnexion.
struct EcranProfil: View {
    private enum Champ: Hashable {
        case age, taille
    }

    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var modele: ModeleProfil?
    @State private var confirmation = false
    @State private var gymbro = false
    @State private var feuillePseudo = false
    @State private var feuilleMotDePasse = false
    @State private var messageSante: String?
    @State private var messageBalance: String?
    @State private var balanceEnCours = false
    @State private var deconnexionBalance = false
    @State private var messageRappel: String?
    @State private var reglagesMuscu: FeuilleReglagesMuscu.Page?
    @State private var santeEnCours = false
    @State private var suppression = false
    @State private var suppressionEnCours = false
    @State private var echecSuppression: String?
    @FocusState private var champ: Champ?

    private var etat: (symbole: String, texte: String) {
        switch application.synchro {
        case .aJour: return ("checkmark.icloud", "Tout est enregistré sur ton compte.")
        case .enCours: return ("arrow.triangle.2.circlepath.icloud", "Synchronisation en cours…")
        case .enAttente: return ("icloud.slash", "Hors ligne : ce que tu notes reste sur cet iPhone et partira au retour du réseau.")
        case .erreur(let message): return ("exclamationmark.icloud", message)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            List {
                SectionVitrineProfil()
                Section {
                    Button { gymbro = true } label: {
                        LabeledContent {
                            HStack(spacing: 8) {
                                if application.gymbroDemandes > 0 {
                                    Text("\(application.gymbroDemandes)").font(.system(size: 12, weight: .heavy)).foregroundStyle(.white)
                                        .padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().fill(Color.red))
                                        .accessibilityLabel("\(application.gymbroDemandes) demande\(application.gymbroDemandes > 1 ? "s" : "") à accepter")
                                }
                                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Gymbro").foregroundStyle(.primary)
                                Text("Tes amis, leur activité, le classement").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                if let modele {
                    objectif(modele)
                    corps(modele)
                }
                SectionPasseProfil()
                SectionBadgesProfil()
                SectionSeancesPrevues()
                Section {
                    Button { reglagesMuscu = .zones } label: {
                        LabeledContent { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) } label: {
                            VStack(alignment: .leading, spacing: 2) { Text("Zones de volume").foregroundStyle(.primary); Text("Séries par semaine, muscle par muscle").font(.caption).foregroundStyle(.secondary) }
                        }
                    }
                    Button { reglagesMuscu = .seance } label: {
                        LabeledContent { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) } label: {
                            VStack(alignment: .leading, spacing: 2) { Text("Séance").foregroundStyle(.primary); Text("Repos, RIR, incréments de charge").font(.caption).foregroundStyle(.secondary) }
                        }
                    }
                } header: {
                    Text("Musculation")
                }
                Section {
                    LabeledContent("Adresse", value: application.email)
                    if application.pseudoIndisponible {
                        LabeledContent("Nom d'utilisateur", value: "—")
                    } else {
                        Button { feuillePseudo = true } label: {
                            LabeledContent("Nom d'utilisateur", value: application.pseudo.map { "@" + $0 } ?? "Pas encore choisi")
                        }
                        .foregroundStyle(.primary)
                    }
                    Button("Changer mon mot de passe") { feuilleMotDePasse = true }
                } header: {
                    Text("Compte")
                } footer: {
                    if application.pseudoIndisponible { Text(Messages.sqlAbsent) }
                }
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Apple Santé")
                            Text(application.santeConnectee ? "Connecté — pas, poids et masse grasse" : "Pas et poids").font(.caption).foregroundStyle(.secondary)
                        }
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
                            .buttonStyle(.borderedProminent)
                        }
                    }
                } header: {
                    Text("Santé")
                } footer: {
                    Text("Les pas des 7 derniers jours, tes pesées et ta masse grasse arrivent tout seuls. Une saisie plus haute n'est jamais écrasée, un jour déjà pesé garde sa pesée.")
                }
                if application.withingsVisible {
                    Section {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Balance Withings")
                                Text(application.withingsConnecte ? "Reliée — poids et composition" : "Pas encore reliée").font(.caption).foregroundStyle(.secondary)
                            }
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
                Section {
                    ForEach(ReglagesRappels.Sorte.allCases, id: \.self) { sorte in
                        LigneRappel(sorte: sorte) { message in messageRappel = message }
                    }
                } header: {
                    Text("Rappels")
                } footer: {
                    if application.notificationsCoupees {
                        Text("Les notifications sont coupées pour Askēsis sur cet iPhone : aucun rappel ne sonnera. Active-les dans Réglages › Askēsis › Notifications.").foregroundStyle(Theme.alerte)
                    } else {
                        Text("Des notifications pour les 7 prochains jours, refaites à chaque repas noté : un rappel devenu inutile disparaît.")
                    }
                }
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
                                 ? (iphone.vision ? "Sur ton iPhone : le texte et les photos se lisent sans réseau, rien ne part sur internet."
                                                  : "Sur ton iPhone : le texte se lit sans réseau, rien ne part sur internet. Les photos viendront avec iOS 27.")
                                 : "L'IA en ligne (Gemini) lit aussi les photos ; elle te demande ton accord avant le premier envoi.")
                                .font(.footnote).foregroundStyle(.secondary)
                        } else {
                            Text(iphone.raison + " : l'IA en ligne répond à sa place.").font(.footnote).foregroundStyle(Theme.alerte)
                        }
                    }
                    if let accord = application.accordIADonne {
                        LabeledContent {
                            Button("Retirer") { application.retirerAccordIA() }
                        } label: {
                            Text("Partage avec l'IA (Gemini) accepté le \(EcranProfil.dateLongue(accord)).")
                        }
                    } else {
                        Text("Askēsis te demandera ton accord avant le premier envoi à l'IA (Gemini).").foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Intelligence artificielle")
                } footer: {
                    Text("Seuls la photo ou la description d'un repas partent chez Google, jamais ton nom ni ton email.")
                }
                .id("section-ia")
                Section {
                    Button {
                        application.reafficherPremiersPas()
                        application.rappelTouche = "repas"
                    } label: {
                        LabeledContent { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Revoir les premiers pas").foregroundStyle(.primary)
                                Text("La carte d'étapes du haut de Repas").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("Aide")
                }
                Section("Synchronisation") {
                    Label(etat.texte, systemImage: etat.symbole)
                    if let erreur = application.erreurStockage {
                        Label("L'enregistrement sur cet iPhone a échoué : \(erreur)", systemImage: "externaldrive.badge.exclamationmark")
                            .foregroundStyle(Theme.alerte)
                    }
                    Button("Synchroniser maintenant") {
                        Task { await application.synchroniser(.manuel) }
                    }
                    .disabled(application.synchro == .enCours)
                }
                Section {
                    Button("Se déconnecter", role: .destructive) { confirmation = true }
                } footer: {
                    Text("Ce que tu as noté reste gardé sur cet iPhone pour ce compte.")
                }
                Section {
                    Button("Supprimer mon compte", role: .destructive) { suppression = true }
                        .disabled(suppressionEnCours)
                } footer: {
                    Text("Efface pour de bon ton compte et toutes tes données, sur tous tes appareils.")
                }
                Section {
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                } footer: {
                    Text("Version d'essai de l'app iPhone : l'appli complète reste disponible à côté, sur le même compte.")
                }
            }
            .sheet(item: $reglagesMuscu) { page in FeuilleReglagesMuscu(page: page) }
            .navigationTitle("Profil")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { champ = nil }.fontWeight(.semibold)
                }
            }
            .confirmationDialog("Se déconnecter de ce compte ?", isPresented: $confirmation, titleVisibility: .visible) {
                Button("Se déconnecter", role: .destructive) {
                    Task { await application.deconnecter() }
                }
                Button("Annuler", role: .cancel) {}
            }
            // Les captures de l'écran : la liste défilée jusqu'à la section de l'IA.
            .task {
                guard demonstration == "profil-ia" || demonstration == "seances-prevues" else { return }
                try? await Task.sleep(for: .milliseconds(400))
                proxy.scrollTo(demonstration == "profil-ia" ? "section-ia" : "section-seances", anchor: demonstration == "profil-ia" ? .top : .center)
            }
            }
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
        .alert("Rappels", isPresented: Binding(get: { messageRappel != nil }, set: { if !$0 { messageRappel = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(messageRappel ?? "")
        }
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
        .sheet(isPresented: $gymbro) { EcranGymbro() }
        // Une alerte de défi (dépassé…) demande d'ouvrir Gymbro.
        .onChange(of: application.ouvrirGymbro) { _, o in if o != nil { gymbro = true } }
        .onAppear { if application.ouvrirGymbro != nil { gymbro = true } }
        // Pour les captures : l'écran Gymbro ouvert.
        .task { if (demonstration ?? "").hasPrefix("gymbro") { try? await Task.sleep(for: .milliseconds(500)); gymbro = true } }
        .sheet(isPresented: $feuillePseudo) { FeuillePseudo() }
        .sheet(isPresented: $feuilleMotDePasse) { FeuilleMotDePasse() }
        .task {
            if modele == nil { modele = ModeleProfil(application: application) }
        }
        // Ce qui arrive d'un autre appareil se voit ici — sauf dans un champ en cours de saisie.
        .onChange(of: application.version) { _, _ in
            if champ == nil { modele?.rafraichir() }
        }
        // L'âge et la taille s'enregistrent quand on quitte leur champ.
        .onChange(of: champ) { ancien, _ in
            if ancien != nil { modele?.enregistrerCorps() }
        }
        .onDisappear { modele?.enregistrerCorps() }
    }

    /// L'objectif (il vaut à partir d'aujourd'hui) et son ajustement d'après la balance.
    private func objectif(_ modele: ModeleProfil) -> some View {
        Section {
            Picker("Objectif actuel", selection: Binding(get: { modele.fiche.objectif }, set: { modele.choisirObjectif($0) })) {
                ForEach(FicheProfil.objectifs) { choix in
                    Text(choix.nom).tag(choix.id)
                }
            }
            Toggle("Ajuster mon objectif d'après ma balance", isOn: Binding(get: { modele.fiche.suitLaBalance }, set: { modele.suivreLaBalance($0) }))
                .disabled(!modele.fiche.balanceReglable)
        } header: {
            Text("Objectif")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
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
            Picker("Sexe", selection: Binding(get: { modele.fiche.sexe }, set: { modele.choisirSexe($0) })) {
                Text("Homme").tag("m")
                Text("Femme").tag("f")
            }
            HStack {
                Text("Âge")
                Spacer()
                TextField("25", text: Binding(get: { modele.age }, set: { modele.age = $0 }))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 90)
                    .focused($champ, equals: .age)
                    .accessibilityLabel("Âge")
                Text("ans").foregroundStyle(.secondary).frame(width: 34, alignment: .leading)
            }
            HStack {
                Text("Taille")
                Spacer()
                TextField("175", text: Binding(get: { modele.taille }, set: { modele.taille = $0 }))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 90)
                    .focused($champ, equals: .taille)
                    .accessibilityLabel("Taille en centimètres")
                Text("cm").foregroundStyle(.secondary).frame(width: 34, alignment: .leading)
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

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(sorte.titre)
                Text(sorte.precision).font(.caption).foregroundStyle(.secondary)
            }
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
