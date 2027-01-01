import SwiftUI
import AskesisCoeur

/// Se connecter à son compte Askēsis, ou en créer un (même formulaire que le site : adresse, mot de passe, nom
/// d'utilisateur, deux accords), et demander un nouveau mot de passe.
struct EcranConnexion: View {
    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    /// Créer un compte, ou se connecter.
    @State private var creation: Bool
    /// Revoir à quoi sert Askēsis.
    private let presentation: (() -> Void)?
    @State private var email = ""
    @State private var motDePasse = ""
    @State private var pseudo = ""
    @State private var conditions = false
    @State private var sante = false
    /// Ce qui s'affiche sous le formulaire : une erreur, ou une information (compte créé, email envoyé).
    @State private var note: (texte: String, erreur: Bool)?
    @State private var enCours = false
    /// L'adresse pour laquelle on demande de confirmer l'envoi d'un email de réinitialisation.
    @State private var question: String?
    @State private var reponseALaQuestion = ReponseEnAttente()
    @FocusState private var champ: Champ?

    private enum Champ {
        case email, motDePasse, pseudo
    }

    init(creation: Bool = false, presentation: (() -> Void)? = nil) {
        _creation = State(initialValue: creation)
        self.presentation = presentation
    }

    /// Les pages des conditions et de la confidentialité sont celles du site.
    private var site: String { application.reglages.retourEmail }

    /// Un texte avec ses liens : l'adresse contient une valeur, un simple `Text` ne la suivait pas.
    private static func avecLiens(_ texte: String) -> AttributedString { (try? AttributedString(markdown: texte)) ?? AttributedString(texte) }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                VStack(spacing: 10) {
                    // Hector accueille, sur son rond ocre : l'épaule et la cape s'arrêtent au bord du rond.
                    Olive(humeur: .joyeuse, salue: true, taille: 130)
                        .padding(.top, 14)
                        .frame(width: 174, height: 174, alignment: .bottom)
                        .background(Pastel.hector.fond, in: Circle())
                        .padding(.bottom, 6)
                    Text(creation ? "Salut, moi c'est Hector." : "Askēsis")
                        .font(.system(size: creation ? 30 : 42, weight: .black, design: .rounded))
                        .foregroundStyle(Theme.encre)
                        .multilineTextAlignment(.center)
                    Text(creation ? "Crée ton compte : un compte par personne. Je t'aide à manger juste et à progresser à la salle."
                                  : "Tes repas, tes séances, tes progrès.\nUn petit pas par jour.")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.gris)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 24)
                .padding(.bottom, 4)

                if let avis = application.avis {
                    Label(avis, systemImage: "info.circle.fill")
                        .font(.footnote)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(Pastel.sable.fond, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
                    SecureField(creation ? "Mot de passe (6 caractères minimum)" : "Mot de passe", text: $motDePasse)
                        .textContentType(creation ? .newPassword : .password)
                        .submitLabel(creation ? .next : .go)
                        .focused($champ, equals: .motDePasse)
                        .onSubmit { if creation { champ = .pseudo } else { valider() } }
                        .champDeSaisie()
                    if creation {
                        VStack(alignment: .leading, spacing: 6) {
                            TextField("Nom d'utilisateur (ex : alex.fit)", text: $pseudo)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .submitLabel(.done)
                                .focused($champ, equals: .pseudo)
                                .onSubmit { champ = nil }
                                .onChange(of: pseudo) { _, nouveau in
                                    if nouveau.count > 20 { pseudo = String(nouveau.prefix(20)) }
                                }
                                .champDeSaisie()
                            Text("3 à 20 caractères : minuscules, chiffres, point ou tiret bas. Tes gymbros te trouveront avec ce nom.")
                                .font(.caption)
                                .foregroundStyle(Theme.gris)
                                .padding(.horizontal, 4)
                        }
                        VStack(alignment: .leading, spacing: 12) {
                            Accord(coche: $conditions) {
                                Text(Self.avecLiens("J'accepte les [conditions d'utilisation](\(site)cgv.html) (aucun contenu choquant toléré dans Gymbro) et la [politique de confidentialité](\(site)confidentialite.html)."))
                            }
                            Accord(coche: $sante) {
                                Text("J'accepte que mes données de santé (poids, mensurations, repas, séances) soient enregistrées sur mon compte pour faire fonctionner l'appli.")
                            }
                        }
                        .padding(.top, 4)
                    }
                }

                if let note {
                    Label(note.texte, systemImage: note.erreur ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(note.erreur ? Theme.alerte : Theme.oliveTexte)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isStaticText)
                }

                Button(action: valider) {
                    ZStack {
                        Text(creation ? "Créer mon compte" : "Se connecter").fontWeight(.semibold).foregroundStyle(Theme.surAccent).opacity(enCours ? 0 : 1)
                        if enCours { ProgressView().tint(Theme.surAccent) }
                    }
                    .frame(maxWidth: .infinity, minHeight: 30)
                }
                .buttonStyle(BoutonOlive())
                .controlSize(.large)
                .disabled(enCours)

                HStack {
                    if creation {
                        Button { choisir(creation: false) } label: { Text("J'ai déjà un compte").toucherLarge() }
                    } else {
                        Button { oublie() } label: { Text("Mot de passe oublié ?").toucherLarge() }
                        Spacer()
                        Button { choisir(creation: true) } label: { Text("Créer un compte").toucherLarge() }
                    }
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: creation ? .center : .leading)
                .disabled(enCours)
                if let presentation {
                    Button(action: presentation) { Text("À quoi sert Askēsis ?").toucherLarge() }
                        .font(.subheadline)
                        .disabled(enCours)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
        .background {
            // Un halo clair derrière le haut de l'écran.
            ZStack(alignment: .top) {
                Theme.fond
                RadialGradient(colors: [Theme.carte.opacity(0.8), Theme.carte.opacity(0)], center: .top, startRadius: 0, endRadius: 420)
                    .frame(height: 460)
                    .frame(maxWidth: .infinity)
            }
            .ignoresSafeArea()
        }
        .alert("Mot de passe oublié", isPresented: Binding(get: { question != nil }, set: { if !$0 { repondre(false) } })) {
            Button("Envoyer l'email") { repondre(true) }
            Button("Annuler", role: .cancel) { repondre(false) }
        } message: {
            Text("Recevoir à \(question ?? "") un email pour choisir un nouveau mot de passe ?")
        }
        .task { montrerPourLesCaptures() }
    }

    private func choisir(creation oui: Bool) {
        creation = oui
        note = nil
        if !oui { conditions = false; sante = false }
    }

    private func valider() {
        guard !enCours else { return }
        champ = nil
        enCours = true
        note = nil
        Task {
            if creation {
                let suite = await application.creerCompte(email: email, motDePasse: motDePasse, pseudo: pseudo, conditions: conditions, sante: sante)
                switch suite {
                case .refus(let texte): note = (texte, true)
                case .connecte: break
                case .aConfirmer(let texte):
                    // Retour à « Se connecter », adresse et mot de passe gardés : au retour du mail, un seul geste.
                    choisir(creation: false)
                    note = (texte, false)
                case .existeDeja(let texte):
                    choisir(creation: false)
                    motDePasse = ""
                    note = (texte, true)
                }
            } else if let erreur = await application.connecter(email: email, motDePasse: motDePasse) {
                note = (erreur, true)
            }
            enCours = false
        }
    }

    private func oublie() {
        guard !enCours else { return }
        champ = nil
        enCours = true
        note = nil
        Task {
            let texte = await application.motDePasseOublie(email: email) { adresse in
                await withCheckedContinuation { suite in
                    reponseALaQuestion.suite = suite
                    question = adresse
                }
            }
            if let texte { note = (texte, !texte.hasPrefix("Email envoyé")) }
            enCours = false
        }
    }

    private func repondre(_ oui: Bool) {
        question = nil
        reponseALaQuestion.suite?.resume(returning: oui)
        reponseALaQuestion.suite = nil
    }

    /// Les écrans photographiés par la chaîne de compilation : le formulaire de création rempli, la question du mot
    /// de passe oublié.
    private func montrerPourLesCaptures() {
        #if DEBUG
        switch demonstration ?? "" {
        case "creation":
            creation = true
            email = "toi@exemple.com"
            motDePasse = "secret"
            pseudo = "alex.fit"
            conditions = true
            sante = false
            note = ("Coche les deux cases pour créer ton compte.", true)
        case "oubli":
            email = "toi@exemple.com"
            note = ("Compte créé : ouvre le lien reçu par email pour confirmer ton adresse, puis reviens ici toucher « Se connecter ».", false)
            Task { try? await Task.sleep(for: .milliseconds(300)); oublie() }
        default: break
        }
        #endif
    }
}

/// Une case à cocher avec sa phrase (les accords de la création de compte).
private struct Accord<Texte: View>: View {
    @Binding var coche: Bool
    @ViewBuilder var texte: () -> Texte

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button { coche.toggle() } label: {
                Image(systemName: coche ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(coche ? Theme.accent : Theme.gris)
                    .toucherLarge()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(coche ? "Coché" : "Pas coché")
            texte()
                .font(.footnote)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// La suite d'une question posée à la personne, en attente de sa réponse.
private final class ReponseEnAttente {
    var suite: CheckedContinuation<Bool, Never>?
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
                .foregroundStyle(Theme.encre)
            Text("Un accord à donner d'abord")
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Text("Askēsis garde des données de santé (repas, poids, séances). Pour ce compte, les conditions d'utilisation et ce traitement n'ont pas encore été acceptés.\n\nOuvre le site d'Askēsis, connecte-toi avec \(application.email) et accepte-les, puis reviens ici.")
                .font(.callout)
                .foregroundStyle(Theme.gris)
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
            .buttonStyle(BoutonOlive())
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
