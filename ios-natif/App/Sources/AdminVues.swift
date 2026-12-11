import SwiftUI
import AskesisCoeur

/// Les feuilles de l'Administration qui s'ouvrent depuis l'accueil.
enum FeuilleAdmin: String, Identifiable {
    case tableau, signalements, erreurs, serveur, aliments, recettes, exercices, message, ia, journal, maintenance
    var id: String { rawValue }
}

/// Une question posée avant une action, avec le motif à consigner au journal (`demanderMotif`) : vide permis.
struct DemandeMotif: Identifiable {
    let id = UUID()
    let question: String
    var propose: String = ""
    let action: (String) async -> Void
}

extension View {
    /// La fenêtre « Motif » de l'Administration : la question, le motif (facultatif, gardé au journal), Annuler ou Confirmer.
    func demandeMotif(_ demande: Binding<DemandeMotif?>) -> some View { modifier(FenetreMotif(demande: demande)) }

    /// Un message de l'Administration (résultat d'une action, erreur), avec OK.
    func messageAdmin(_ message: Binding<String?>) -> some View {
        alert("Administration", isPresented: Binding(get: { message.wrappedValue != nil }, set: { if !$0 { message.wrappedValue = nil } })) {
            Button("OK", role: .cancel) { message.wrappedValue = nil }
        } message: { Text(message.wrappedValue ?? "") }
    }
}

private struct FenetreMotif: ViewModifier {
    @Binding var demande: DemandeMotif?
    @State private var motif = ""

    func body(content: Content) -> some View {
        content
            .alert("Motif", isPresented: Binding(get: { demande != nil }, set: { if !$0 { demande = nil } })) {
                TextField("Motif (facultatif, conservé au journal)", text: $motif)
                Button("Annuler", role: .cancel) { demande = nil }
                Button("Confirmer") {
                    let d = demande, m = motif.trimmingCharacters(in: .whitespacesAndNewlines)
                    demande = nil
                    if let d { Task { await d.action(m) } }
                }
            } message: { Text(demande?.question ?? "") }
            .onChange(of: demande?.id) { _, _ in motif = demande?.propose ?? "" }
    }
}

/// Une confirmation de l'Administration : la question, Annuler, et le bouton qui agit.
struct DemandeConfirmation: Identifiable {
    let id = UUID()
    let question: String
    var bouton = "Confirmer"
    var destructif = false
    let action: () async -> Void
}

extension View {
    func confirmationAdmin(_ demande: Binding<DemandeConfirmation?>) -> some View {
        alert("Confirmer", isPresented: Binding(get: { demande.wrappedValue != nil }, set: { if !$0 { demande.wrappedValue = nil } })) {
            Button("Annuler", role: .cancel) { demande.wrappedValue = nil }
            Button(demande.wrappedValue?.bouton ?? "Confirmer", role: demande.wrappedValue?.destructif == true ? .destructive : nil) {
                let d = demande.wrappedValue
                demande.wrappedValue = nil
                if let d { Task { await d.action() } }
            }
        } message: { Text(demande.wrappedValue?.question ?? "") }
    }
}

/// L'onglet Administration (réservé au compte que le serveur reconnaît comme administrateur) : ce qu'il faut
/// surveiller, les comptes, le contenu, les outils — comme l'écran Administration du site.
struct EcranAdmin: View {
    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    @Environment(\.scenePhase) private var phase
    @State private var modele: ModeleAdmin?
    @State private var feuille: FeuilleAdmin?
    @State private var chemin: [String] = []

    var body: some View {
        NavigationStack(path: $chemin) {
            Group {
                if let modele { AccueilAdmin(modele: modele, feuille: $feuille) } else { ProgressView() }
            }
            .navigationTitle("Administration")
            .navigationDestination(for: String.self) { id in
                if let modele { FicheCompteAdmin(modele: ModeleCompteAdmin(admin: modele, id: id)) }
            }
        }
        .task {
            guard modele == nil else { return }
            let m = ModeleAdmin(application: application)
            modele = m
            await m.charger()
            // Pour les captures : la feuille ou la fiche montrée.
            switch demonstration ?? "" {
            case "admin-tableau": feuille = .tableau
            case "admin-signalements": feuille = .signalements
            case "admin-erreurs": feuille = .erreurs
            case "admin-serveur": feuille = .serveur
            case "admin-aliments": feuille = .aliments
            case "admin-recettes": feuille = .recettes
            case "admin-exercices": feuille = .exercices
            case "admin-message": feuille = .message
            case "admin-journal": feuille = .journal
            case "admin-maintenance": feuille = .maintenance
            case "admin-compte": if let c = m.montres.first(where: { $0.id != m.moi }) { chemin = [c.id] }
            default: break
            }
        }
        .onChange(of: phase) { _, p in if p == .active { Task { await modele?.chargerVeille(force: false) } } }
        .sheet(item: $feuille) { f in
            if let modele { FeuilleAdminOuverte(feuille: f, modele: modele) { id in feuille = nil; chemin = [id] } }
        }
    }
}

/// Une feuille de l'Administration, dans sa barre de navigation.
private struct FeuilleAdminOuverte: View {
    let feuille: FeuilleAdmin
    let modele: ModeleAdmin
    /// « Voir le compte » depuis une feuille : la feuille se ferme, la fiche s'ouvre.
    let voirCompte: (String) -> Void

    var body: some View {
        switch feuille {
        case .tableau: FeuilleTableauAdmin(modele: modele)
        case .signalements: FeuilleSignalementsAdmin(modele: ModeleSignalementsAdmin(admin: modele), voirCompte: voirCompte)
        case .erreurs: FeuilleErreursAdmin(modele: ModeleErreursAdmin(admin: modele, compte: nil))
        case .serveur: FeuilleServeurAdmin(modele: modele)
        case .aliments: FeuilleAlimentsAdmin(modele: ModeleAlimentsAdmin(admin: modele), titre: "Aliments")
        case .recettes: FeuilleRecettesAdmin(modele: ModeleRecettesAdmin(admin: modele))
        case .exercices: FeuilleExercicesAdmin(modele: ModeleExercicesAdmin(admin: modele))
        case .message: FeuilleMessageAdmin(modele: ModeleMessageAdmin(admin: modele))
        case .ia: FeuilleIAAdmin(modele: modele)
        case .journal: FeuilleJournalAdmin(modele: ModeleJournalAdmin(admin: modele, cible: nil))
        case .maintenance: FeuilleMaintenanceAdmin(modele: modele)
        }
    }
}

private struct AccueilAdmin: View {
    @Bindable var modele: ModeleAdmin
    @Binding var feuille: FeuilleAdmin?

    var body: some View {
        List {
            Section("À surveiller") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    TuileVeilleVue(titre: "Tableau de bord", symbole: "chart.bar.fill", tuile: modele.tuileTableau) { feuille = .tableau }
                    TuileVeilleVue(titre: "Signalements", symbole: "flag.fill", tuile: modele.tuileSignalements) { feuille = .signalements }
                    TuileVeilleVue(titre: "Erreurs", symbole: "ladybug.fill", tuile: modele.tuileErreurs) { feuille = .erreurs }
                    TuileVeilleVue(titre: "Serveur et SQL", symbole: "server.rack", tuile: modele.tuileServeur) { feuille = .serveur }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            SectionComptesAdmin(modele: modele)
            Section("Contenu") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    TuileContenuAdmin(titre: "Aliments", sous: "À valider et base commune", symbole: "fork.knife", couleurs: Degrade.vert, badge: modele.alimentsAValider) { feuille = .aliments }
                    TuileContenuAdmin(titre: "Recettes", sous: "Recettes partagées", symbole: "frying.pan.fill", couleurs: Degrade.orange) { feuille = .recettes }
                    TuileContenuAdmin(titre: "Exercices", sous: "Vidéos, muscles, faisceaux", symbole: "dumbbell.fill", couleurs: Degrade.teal) { feuille = .exercices }
                    TuileContenuAdmin(titre: "Message à tous", sous: "Un bandeau chez chacun", symbole: "megaphone.fill", couleurs: Degrade.rose) { feuille = .message }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            Section {
                Button { feuille = .ia } label: { LigneVers(symbole: "sparkles", couleurs: Degrade.violet, titre: "IA", precision: "La fonction serveur et ses limites") }
                Button { feuille = .journal } label: { LigneVers(symbole: "list.bullet.rectangle", couleurs: Degrade.bleu, titre: "Journal des actions", precision: "Suspensions, archivages, validations") }
                Button { feuille = .maintenance } label: { LigneVers(symbole: "wrench.and.screwdriver.fill", couleurs: Degrade.gris, titre: "Maintenance", precision: "Unités g/ml, copies d'aliments, doublons") }
            } header: {
                Text("Outils")
            } footer: {
                Text("Askēsis · version du " + Admin.libelleVersion(Application.versionAppli, court: false))
            }
        }
        .listStyle(.insetGrouped)
        .refreshable {
            await modele.charger()
            await modele.chargerVeille(force: true)
        }
    }
}

/// Une tuile « À surveiller » : son titre, le chiffre, la ligne dessous ; rouge pour une alerte, orange à regarder.
private struct TuileVeilleVue: View {
    let titre: String
    let symbole: String
    let tuile: TuileVeille
    let action: () -> Void

    private var couleur: Color { tuile.sorte == "alerte" ? Theme.alerte : tuile.sorte == "attention" ? .orange : Color.primary }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Label(titre, systemImage: symbole).font(.caption.weight(.semibold)).foregroundStyle(Color.secondary).lineLimit(1)
                Text(tuile.valeur).font(.system(size: 26, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(couleur)
                Text(tuile.sous).font(.caption2).foregroundStyle(Color.secondary).lineLimit(2).multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
            .padding(12)
            .background(Theme.carte, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                if !tuile.sorte.isEmpty { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(couleur.opacity(0.45), lineWidth: 1) }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

private struct TuileContenuAdmin: View {
    let titre: String
    let sous: String
    let symbole: String
    let couleurs: [Color]
    var badge = 0
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    TuileIcone(symbole: symbole, couleurs: couleurs, taille: 32)
                    Spacer()
                    if badge > 0 {
                        Text("\(badge)").font(.system(size: 12, weight: .heavy)).foregroundStyle(.white)
                            .padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().fill(Color.red))
                    }
                }
                Text(titre).font(.subheadline.weight(.semibold)).foregroundStyle(Color.primary)
                Text(sous).font(.caption2).foregroundStyle(Color.secondary).lineLimit(2).multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
            .padding(12)
            .background(Theme.carte, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// « Comptes » : la recherche, les filtres avec leurs chiffres, la liste.
private struct SectionComptesAdmin: View {
    @Bindable var modele: ModeleAdmin

    var body: some View {
        Section {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Color.secondary)
                TextField("Rechercher un compte (email ou @pseudo)", text: $modele.recherche)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.emailAddress)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(FiltreComptes.allCases) { f in
                        Button {
                            modele.filtre = f
                        } label: {
                            HStack(spacing: 4) {
                                Text(f.nom)
                                Text(modele.apercu.nombre(f).map { "\($0)" } ?? "—").foregroundStyle(modele.filtre == f ? Color.white.opacity(0.85) : Color.secondary)
                            }
                            .font(.footnote.weight(.semibold))
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .foregroundStyle(modele.filtre == f ? Color.white : Color.primary)
                            .background(Capsule().fill(modele.filtre == f ? Theme.accent : Color.primary.opacity(0.07)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(modele.filtre == f ? .isSelected : [])
                    }
                }
                .padding(.vertical, 2)
            }
            .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            ForEach(modele.montres) { c in
                NavigationLink(value: c.id) { LigneCompteAdmin(compte: c, modele: modele) }
            }
            if modele.montres.count < modele.retenus.count {
                Button("Voir les \(modele.retenus.count) comptes") { modele.listeComplete = true }
            }
        } header: {
            Text("Comptes")
        } footer: {
            if !modele.phrase.isEmpty { Text(modele.phrase) }
        }
    }
}

private struct LigneCompteAdmin: View {
    let compte: CompteAdmin
    let modele: ModeleAdmin

    var body: some View {
        HStack(spacing: 12) {
            BulleGymbro(pseudo: compte.pseudo ?? compte.email ?? "?", taille: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(compte.nom).font(.subheadline.weight(.semibold)).lineLimit(1)
                Text(modele.sousTitre(compte)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 6)
            EtiquetteCompteVue(etiquette: modele.etiquette(compte))
        }
        .accessibilityElement(children: .combine)
    }
}

/// L'étiquette d'un compte : une pastille (Toi, Signalé, Suspendu, Archivé, En séance, Nouveau) ou, à droite en gris,
/// « Inactif » ou depuis quand il s'est synchronisé.
struct EtiquetteCompteVue: View {
    let etiquette: EtiquetteCompte

    var body: some View {
        switch etiquette {
        case .inactif, .depuis:
            Text(etiquette.texte).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        default:
            PuceAdminVue(puce: PuceAdmin(etiquette.texte, sorte))
        }
    }

    private var sorte: String {
        switch etiquette {
        case .signale: return "alerte"
        case .suspendu: return "attention"
        case .enSeance: return "direct"
        default: return ""
        }
    }
}

/// Une pastille : Actif (vert), Suspendu (orange), Signalé (rouge), En séance (point vert)…
struct PuceAdminVue: View {
    let puce: PuceAdmin

    private var couleur: Color {
        switch puce.sorte {
        case "ok", "direct": return Theme.accent
        case "attention": return .orange
        case "alerte": return Theme.alerte
        default: return .secondary
        }
    }

    var body: some View {
        HStack(spacing: 4) {
            if puce.sorte == "direct" { Circle().fill(Theme.accent).frame(width: 6, height: 6) }
            if puce.sorte == "alerte" { Image(systemName: "flag.fill").font(.system(size: 9)) }
            Text(puce.texte)
        }
        .font(.caption2.weight(.bold))
        .foregroundStyle(couleur)
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(Capsule().fill(couleur.opacity(0.13)))
    }
}

/// Un état : une icône ET un mot, jamais la couleur seule (`etatAdminHTML`).
struct EtatAdminVue: View {
    let sorte: EtatAdmin
    let texte: String

    var body: some View {
        Label(texte, systemImage: symbole)
            .font(.caption.weight(.semibold))
            .foregroundStyle(couleur)
            .labelStyle(.titleAndIcon)
    }

    private var symbole: String {
        switch sorte {
        case .ok: return "checkmark.circle"
        case .ko: return "xmark.circle"
        case .attention: return "exclamationmark.triangle"
        case .attente: return "clock"
        case .neutre: return "info.circle"
        }
    }
    private var couleur: Color {
        switch sorte {
        case .ok: return Theme.accent
        case .ko: return Theme.alerte
        case .attention: return .orange
        default: return .secondary
        }
    }
}
