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
