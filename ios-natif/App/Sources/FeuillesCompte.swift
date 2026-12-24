import SwiftUI
import AskesisCoeur

/// Choisir (ou changer) son nom d'utilisateur : celui que les gymbros cherchent pour comparer des séances. Même
/// règle que sur le site : 3 à 20 caractères, minuscules, chiffres, point ou tiret bas.
struct FeuillePseudo: View {
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @State private var saisie = ""
    @State private var erreur = ""
    @State private var enCours = false
    @FocusState private var focus: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 4) {
                        Text("@").foregroundStyle(Theme.gris)
                        TextField("alex.fit", text: $saisie)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .focused($focus)
                            .onSubmit(enregistrer)
                            .onChange(of: saisie) { _, nouveau in
                                if nouveau.count > 20 { saisie = String(nouveau.prefix(20)) }
                            }
                    }
                } header: {
                    Text("Nom d'utilisateur")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(application.pseudo == nil
                            ? "Choisis ton nom d'utilisateur : c'est lui que tes gymbros chercheront pour comparer vos séances."
                            : "Ton nom d'utilisateur permet à tes gymbros de te retrouver.")
                        Text("3 à 20 caractères : minuscules, chiffres, point ou tiret bas.")
                        if !erreur.isEmpty {
                            Text(erreur).foregroundStyle(Theme.alerte).accessibilityLabel("Erreur : \(erreur)")
                        }
                    }
                }
            }
            .navigationTitle(application.pseudo == nil ? "Ton nom" : "Nom d'utilisateur")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(application.pseudo == nil ? "Plus tard" : "Annuler") { fermer() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if enCours { ProgressView() } else { Button("Enregistrer", action: enregistrer).fontWeight(.semibold) }
                }
            }
        }
        .onAppear {
            saisie = application.pseudo ?? ""
            focus = true
        }
        .presentationDetents([.medium])
    }

    private func enregistrer() {
        guard !enCours else { return }
        enCours = true
        erreur = ""
        Task {
            erreur = await application.enregistrerPseudo(saisie)
            enCours = false
            if erreur.isEmpty { fermer() }
        }
    }
}

/// Choisir un nouveau mot de passe, connecté.
struct FeuilleMotDePasse: View {
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @State private var nouveau = ""
    @State private var note: (texte: String, erreur: Bool)?
    @State private var enCours = false
    @FocusState private var focus: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Nouveau mot de passe", text: $nouveau)
                        .textContentType(.newPassword)
                        .submitLabel(.done)
                        .focused($focus)
                        .onSubmit(valider)
                } header: {
                    Text("Nouveau mot de passe")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("6 caractères minimum. Tes autres appareils restent connectés.")
                        if let note {
                            Text(note.texte).foregroundStyle(note.erreur ? Theme.alerte : Theme.oliveTexte)
                        }
                    }
                }
            }
            .navigationTitle("Mot de passe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(note?.erreur == false ? "Fermer" : "Annuler") { fermer() } }
                ToolbarItem(placement: .confirmationAction) {
                    if enCours { ProgressView() } else { Button("Enregistrer", action: valider).fontWeight(.semibold).disabled(note?.erreur == false) }
                }
            }
        }
        .onAppear { focus = true }
        .presentationDetents([.medium])
    }

    private func valider() {
        guard !enCours, note?.erreur != false else { return }
        enCours = true
        note = nil
        Task {
            if let erreur = await application.changerMotDePasse(nouveau) {
                note = (erreur, true)
            } else {
                nouveau = ""
                focus = false
                note = (Application.motDePasseMisAJour, false)
            }
            enCours = false
        }
    }
}
