import SwiftUI
import AskesisCoeur

/// Se connecter à son compte Askēsis.
struct EcranConnexion: View {
    @Environment(Application.self) private var application
    @State private var email = ""
    @State private var motDePasse = ""
    @State private var erreur: String?
    @State private var enCours = false
    @FocusState private var champ: Champ?

    private enum Champ {
        case email, motDePasse
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 8) {
                    Text("Askēsis")
                        .font(.system(size: 46, weight: .heavy, design: .rounded))
                    Text("Tes repas, tes séances, tes progrès.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 64)
                .padding(.bottom, 8)

                if let avis = application.avis {
                    Label(avis, systemImage: "info.circle.fill")
                        .font(.footnote)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                VStack(spacing: 12) {
                    TextField("Adresse email", text: $email)
                        .textContentType(.username)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.next)
                        .focused($champ, equals: .email)
                        .onSubmit { champ = .motDePasse }
                        .champDeSaisie()
                    SecureField("Mot de passe", text: $motDePasse)
                        .textContentType(.password)
                        .submitLabel(.go)
                        .focused($champ, equals: .motDePasse)
                        .onSubmit(connecter)
                        .champDeSaisie()
                }

                if let erreur {
                    Label(erreur, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(Theme.alerte)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isStaticText)
                }

                Button(action: connecter) {
                    ZStack {
                        Text("Se connecter").fontWeight(.semibold).foregroundStyle(Theme.surAccent).opacity(enCours ? 0 : 1)
                        if enCours { ProgressView().tint(Theme.surAccent) }
                    }
                    .frame(maxWidth: .infinity, minHeight: 30)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(enCours)

                Text("Pas encore de compte ? Crée-le sur le site d'Askēsis, puis reviens te connecter ici.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.fond.ignoresSafeArea())
    }

    private func connecter() {
        guard !enCours else { return }
        champ = nil
        enCours = true
        erreur = nil
        Task {
            erreur = await application.connecter(email: email, motDePasse: motDePasse)
            enCours = false
        }
    }
}

/// Le compte est connecté, mais les conditions et le traitement des données de santé n'ont pas été acceptés : rien
/// n'est lu ni envoyé tant que ce n'est pas fait.
struct EcranAccord: View {
    @Environment(Application.self) private var application
    @State private var message: String?
    @State private var enCours = false

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 44))
                .foregroundStyle(Theme.accent)
            Text("Un accord à donner d'abord")
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Text("Askēsis garde des données de santé (repas, poids, séances). Pour ce compte, les conditions d'utilisation et ce traitement n'ont pas encore été acceptés.\n\nOuvre le site d'Askēsis, connecte-toi avec \(application.email) et accepte-les, puis reviens ici.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let message {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(Theme.alerte)
                    .multilineTextAlignment(.center)
            }
            Spacer()
            Button {
                enCours = true
                Task {
                    message = await application.reverifierAccord()
                    enCours = false
                }
            } label: {
                ZStack {
                    Text("C'est fait, vérifier").fontWeight(.semibold).foregroundStyle(Theme.surAccent).opacity(enCours ? 0 : 1)
                    if enCours { ProgressView().tint(Theme.surAccent) }
                }
                .frame(maxWidth: .infinity, minHeight: 30)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(enCours)
            Button("Se déconnecter") {
                Task { await application.deconnecter() }
            }
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 24)
        .background(Theme.fond.ignoresSafeArea())
    }
}

/// Le compte, l'état de la synchronisation, la déconnexion.
struct EcranProfil: View {
    @Environment(Application.self) private var application
    @State private var confirmation = false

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
                Section("Compte") {
                    LabeledContent("Adresse", value: application.email)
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
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                } footer: {
                    Text("Version d'essai de l'app iPhone. Séance, Progrès et le reste arrivent ; l'appli complète reste disponible à côté, sur le même compte.")
                }
            }
            .navigationTitle("Profil")
            .confirmationDialog("Se déconnecter de ce compte ?", isPresented: $confirmation, titleVisibility: .visible) {
                Button("Se déconnecter", role: .destructive) {
                    Task { await application.deconnecter() }
                }
                Button("Annuler", role: .cancel) {}
            }
        }
    }
}
