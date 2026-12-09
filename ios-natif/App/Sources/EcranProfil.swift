import SwiftUI
import AskesisCoeur

/// Le profil : l'objectif et ce qui sert aux calculs (sexe, âge, taille), puis le compte, l'état de la
/// synchronisation et la déconnexion.
struct EcranProfil: View {
    private enum Champ: Hashable {
        case age, taille
    }

    @Environment(Application.self) private var application
    @State private var modele: ModeleProfil?
    @State private var confirmation = false
    @State private var feuillePseudo = false
    @State private var feuilleMotDePasse = false
    @State private var messageSante: String?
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
            List {
                if let modele {
                    objectif(modele)
                    corps(modele)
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
                    Text("Version d'essai de l'app iPhone. Séance, Progrès et le reste arrivent ; l'appli complète reste disponible à côté, sur le même compte.")
                }
            }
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
        .alert("Apple Santé", isPresented: Binding(get: { messageSante != nil }, set: { if !$0 { messageSante = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(messageSante ?? "")
        }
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
