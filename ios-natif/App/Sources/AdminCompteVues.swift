import SwiftUI
import UIKit
import UniformTypeIdentifiers
import AskesisCoeur

/// Un fichier exporté, prêt à partager.
struct FichierExport: Identifiable {
    let id = UUID()
    let url: URL
}

/// La page d'un compte (`rendreCompteAdmin`) : identité, faits, diagnostic, données, abonnement, objectif adapté et,
/// tout en bas, la zone sensible (absente pour son propre compte).
struct FicheCompteAdmin: View {
    @State private var modele: ModeleCompteAdmin
    @State private var motif: DemandeMotif?
    @State private var confirmation: DemandeConfirmation?
    @State private var message: String?
    /// Le résultat d'une feuille, dit une fois qu'elle est refermée.
    @State private var aDire: String?
    @State private var efface = false
    @State private var effacement = false
    @State private var rattachement = false
    @State private var journal = false
    @State private var erreurs = false
    @State private var aliments = false
    @State private var stats = false
    @State private var export: FichierExport?
    @State private var importer = false
    @Environment(\.dismiss) private var fermer

    init(modele: ModeleCompteAdmin) { _modele = State(initialValue: modele) }

    private func direLeResultat() {
        if let aDire { message = aDire }
        aDire = nil
    }

    var body: some View {
        List {
            Section { EnteteCompteAdmin(modele: modele) }
                .listRowBackground(Color.clear)
            Section { FaitsCompteAdmin(faits: modele.faits) }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            Section("Diagnostic") { DiagnosticCompteAdmin(modele: modele) { erreurs = true } }
            Section("Données") { donnees }
            Section("Abonnement") { abonnement }
            Section {
                ObjectifAdapteAdmin(modele: modele)
            } header: { Text("Objectif adapté") } footer: {
                if let a = modele.ajustements { Text(a.note) } else if !modele.ajustementMessage.isEmpty { Text(modele.ajustementMessage) }
            }
            if !modele.moi { zoneSensible }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(modele.compte.nom)
        .navigationBarTitleDisplayMode(.inline)
        .task { await modele.charger() }
        .demandeMotif($motif)
        .confirmationAdmin($confirmation)
        .messageAdmin($message)
        // Le résultat se dit une fois la feuille refermée ; un compte effacé n'a plus de fiche : on en sort après l'avoir lu.
        .sheet(isPresented: $effacement, onDismiss: direLeResultat) {
            FeuilleEffacementAdmin(modele: modele) { ok in
                if ok {
                    aDire = ModeleAdmin.compteEfface
                    efface = true
                }
                effacement = false
            }
        }
        .onChange(of: message) { _, m in if m == nil && efface { fermer() } }
        .sheet(isPresented: $rattachement, onDismiss: direLeResultat) { FeuilleRattachementAdmin(modele: modele) { aDire = $0 } }
        .sheet(isPresented: $journal) { FeuilleJournalAdmin(modele: ModeleJournalAdmin(admin: modele.admin, cible: modele.id)) }
        .sheet(isPresented: $erreurs) { FeuilleErreursAdmin(modele: ModeleErreursAdmin(admin: modele.admin, compte: modele.id)) }
        .sheet(isPresented: $aliments) {
            FeuilleAlimentsAdmin(modele: ModeleAlimentsAdmin(admin: modele.admin, createur: modele.compte.email ?? ""), titre: "Aliments de " + (modele.compte.email ?? "ce compte"))
        }
        .sheet(isPresented: $stats) { StatistiquesCompteAdmin(modele: modele) }
        .sheet(item: $export) { f in PartageFichier(url: f.url) }
        .fileImporter(isPresented: $importer, allowedContentTypes: [.json]) { resultat in
            guard case .success(let url) = resultat else { return }
            let acces = url.startAccessingSecurityScopedResource()
            defer { if acces { url.stopAccessingSecurityScopedResource() } }
            guard let donnees = try? Data(contentsOf: url) else { message = "Lecture du fichier impossible."; return }
            switch modele.lireImport(donnees) {
            case .failure(let e): message = e.texte
            case .success(let i):
                confirmation = DemandeConfirmation(question: modele.questionImport(i)) { message = await modele.importer(i) }
            }
        }
    }

    @ViewBuilder private var donnees: some View {
        Button { stats = true } label: { LigneVers(symbole: "chart.xyaxis.line", couleurs: Degrade.bleu, titre: "Statistiques", precision: "Poids, repas, séances, graphiques") }
        Button { aliments = true } label: { LigneVers(symbole: "fork.knife", couleurs: Degrade.vert, titre: "Aliments créés", precision: "Voir et gérer ses aliments") }
        Button { journal = true } label: { LigneVers(symbole: "clock.arrow.circlepath", couleurs: Degrade.indigo, titre: "Historique", precision: "Actions passées sur ce compte") }
        Button {
            Task {
                switch await modele.exporter() {
                case .failure(let e): message = e.texte
                case .success(let f):
                    let url = FileManager.default.temporaryDirectory.appendingPathComponent(f.nom)
                    do { try f.donnees.write(to: url); export = FichierExport(url: url) } catch { message = "Erreur export : \(error.localizedDescription)" }
                }
            }
        } label: { LigneVers(symbole: "square.and.arrow.up", couleurs: Degrade.cyan, titre: "Exporter les données", precision: "Fichier JSON du compte") }
        if !modele.moi {
            Button { importer = true } label: { LigneVers(symbole: "square.and.arrow.down", couleurs: Degrade.orange, titre: "Importer des données", precision: "Remplace ses journées") }
        }
    }

    @ViewBuilder private var abonnement: some View {
        if let m = modele.proMessage {
            Text(m).font(.footnote).foregroundStyle(.secondary)
        } else {
            HStack(spacing: 12) {
                TuileIcone(symbole: "crown.fill", couleurs: Degrade.or)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Askēsis Pro").font(.caption).foregroundStyle(.secondary)
                    Text(modele.libellePro ?? "…").font(.subheadline.weight(.semibold))
                }
                Spacer()
                if modele.libellePro != nil && !modele.proValide {
                    Button("Offrir Pro") { Task { message = await modele.basculerPro(offrir: true) } }.buttonStyle(.bordered).controlSize(.small)
                }
                if modele.proOffert {
                    Button("Retirer") { Task { message = await modele.basculerPro(offrir: false) } }.buttonStyle(.bordered).controlSize(.small)
                }
            }
        }
    }

    private var zoneSensible: some View {
        let c = modele.compte
        let suspendu = c.statut == "suspendu", archive = c.statut == "supprime"
        return Section {
            Button { rattachement = true } label: { LigneVers(symbole: "arrow.left.arrow.right", couleurs: Degrade.indigo, titre: "Rattacher les données", precision: "Les transférer vers un autre compte") }
            Button {
                motif = DemandeMotif(question: modele.admin.questionSuspendre(modele.id)) { m in message = await modele.admin.suspendre(modele.id, motif: m) }
            } label: {
                LigneVers(symbole: suspendu ? "play.fill" : "pause.fill", couleurs: Degrade.orange, titre: suspendu ? "Réactiver" : "Suspendre",
                          precision: suspendu ? "Il pourra de nouveau se connecter" : "Bloque la connexion · réversible")
            }
            Button {
                motif = DemandeMotif(question: modele.admin.questionArchiver(modele.id)) { m in message = await modele.admin.archiver(modele.id, motif: m) }
            } label: {
                LigneVers(symbole: "archivebox.fill", couleurs: Degrade.gris, titre: archive ? "Désarchiver" : "Archiver",
                          precision: archive ? "Rétablit l’accès au compte" : "Bloque et garde les données (ex-« Supprimer »)")
            }
            Button { effacement = true } label: { LigneVers(symbole: "trash.fill", couleurs: Degrade.rouge, titre: "Effacer définitivement", precision: "Irréversible : compte et données") }
        } header: {
            Text("Zone sensible").foregroundStyle(Theme.alerte)
        }
    }
}

private struct EnteteCompteAdmin: View {
    let modele: ModeleCompteAdmin

    var body: some View {
        let c = modele.compte
        VStack(spacing: 8) {
            BulleGymbro(pseudo: c.pseudo ?? c.email ?? "?", taille: 76)
            Text(c.nom).font(.title3.weight(.bold)).multilineTextAlignment(.center)
            if c.pseudo != nil, let e = c.email { Text(e).font(.footnote).foregroundStyle(.secondary).textSelection(.enabled) }
            HStack(spacing: 6) { ForEach(modele.puces) { PuceAdminVue(puce: $0) } }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct FaitsCompteAdmin: View {
    let faits: [(titre: String, valeur: String)]

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(faits.indices, id: \.self) { i in
                VStack(alignment: .leading, spacing: 3) {
                    Text(faits[i].titre).font(.caption2).foregroundStyle(.secondary)
                    Text(faits[i].valeur).font(.footnote.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, minHeight: 50, alignment: .topLeading)
                .padding(10)
                .carteOlive(12)
            }
        }
    }
}

private struct DiagnosticCompteAdmin: View {
    let modele: ModeleCompteAdmin
    let ouvrirErreurs: () -> Void

    var body: some View {
        if !modele.diagnostic.isEmpty {
            Text(modele.diagnostic).font(.footnote).foregroundStyle(.secondary)
        } else if let d = modele.details {
            if d.appareils.isEmpty {
                LibelleReglage(symbole: "iphone", couleurs: Degrade.gris, titre: "Aucun appareil connu", precision: "Il apparaît à sa prochaine synchro avec cette version.")
            }
            ForEach(d.appareils) { a in
                HStack {
                    LibelleReglage(symbole: a.mobile ? "iphone" : "desktopcomputer", couleurs: Degrade.bleu, titre: a.plateforme, precision: a.detail)
                    Spacer(minLength: 6)
                    if let aJour = a.aJour { EtatAdminVue(sorte: aJour ? .ok : .attention, texte: aJour ? "À jour" : "Ancienne") }
                }
            }
            Button(action: ouvrirErreurs) {
                HStack {
                    LibelleReglage(symbole: "ladybug.fill", couleurs: Degrade.rouge, titre: "Erreurs sur 7 jours", precision: d.erreurs7j > 0 ? d.derniereErreur : "Aucune")
                    Spacer()
                    Text("\(d.erreurs7j)").font(.subheadline.weight(.bold)).foregroundStyle(d.erreurs7j > 0 ? Theme.alerte : Theme.gris)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(uiColor: .tertiaryLabel))
                }
            }
        }
    }
}

/// L'objectif adapté semaine par semaine (le plus récent en haut).
private struct ObjectifAdapteAdmin: View {
    let modele: ModeleCompteAdmin

    var body: some View {
        if let a = modele.ajustements, !a.semaines.isEmpty {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
                GridRow {
                    ForEach(["Semaine du", "Ajust.", "Réelle", "Formule", "Jours · pesées"], id: \.self) { Text($0).font(.caption2.weight(.semibold)).foregroundStyle(.secondary) }
                }
                ForEach(a.semaines) { s in
                    GridRow {
                        Text(s.semaine)
                        Text(s.ajustement).fontWeight(.bold)
                        Text(s.reelle)
                        Text(s.formule)
                        Text(s.joursPesees)
                    }
                    .font(.caption)
                    .monospacedDigit()
                }
            }
        } else if modele.ajustements == nil && modele.ajustementMessage == "Chargement…" {
            Text("Chargement…").font(.footnote).foregroundStyle(.secondary)
        }
    }
}

/// « Suppression définitive » (`demarrerConfirmationSuppression`) : trente secondes, l'adresse retapée, le mot de passe
/// de l'administrateur.
private struct FeuilleEffacementAdmin: View {
    let modele: ModeleCompteAdmin
    let fini: (Bool) -> Void
    @State private var saisie = ""
    @State private var motDePasse = ""
    @State private var restant = 30
    @State private var note = ""
    @State private var enCours = false

    private var attendu: String { modele.compte.email ?? modele.id }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Cette action est irréversible. Toutes les journées et le profil de ") + Text(attendu).bold() + Text(" seront effacés pour toujours — impossible à annuler ou à rattacher ensuite.")
                }
                Section("Tape l'identifiant affiché ci-dessus pour confirmer") {
                    TextField(attendu, text: $saisie).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.emailAddress)
                    if modele.compte.email == nil {
                        Text("Ce compte n'a pas d'email associé (identifiant libre) : tape-le tel qu'affiché ci-dessus à la place.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section("Ton mot de passe administrateur") {
                    SecureField("Mot de passe", text: $motDePasse).textContentType(.password)
                }
                if !note.isEmpty { Section { Text(note).foregroundStyle(Theme.alerte) } }
                Section {
                    Button(role: .destructive) {
                        Task {
                            enCours = true
                            note = "Vérification du mot de passe…"
                            if let e = await modele.admin.effacer(modele.id, saisie: saisie, motDePasse: motDePasse) { note = e; enCours = false } else { fini(true) }
                        }
                    } label: {
                        Label(restant > 0 ? "Confirmer dans \(restant)s…" : "Confirmer la suppression définitive", systemImage: "trash")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(restant > 0 || enCours)
                }
            }
            .navigationTitle("Suppression définitive")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fini(false) } } }
            .task {
                while restant > 0 {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    restant -= 1
                }
            }
        }
    }
}

/// « Rattacher les données » : le compte qui les reçoit (`ouvrirRattachementFeuille`).
private struct FeuilleRattachementAdmin: View {
    let modele: ModeleCompteAdmin
    let message: (String) -> Void
    @State private var motif: DemandeMotif?
    @Environment(\.dismiss) private var fermer

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Toutes les journées de ") + Text(modele.compte.nomCourt).bold() + Text(" seront transférées au compte choisi. Action irréversible.")
                }
                let cibles = modele.admin.ciblesRattachement(modele.id)
                if cibles.isEmpty { Text("Aucun autre compte disponible pour le rattachement.").foregroundStyle(.secondary) }
                ForEach(cibles) { c in
                    Button {
                        motif = DemandeMotif(question: modele.admin.questionRattacher(modele.id, vers: c)) { m in
                            let r = await modele.admin.rattacher(modele.id, vers: c, motif: m)
                            message(r)
                            fermer()
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.nomCourt).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.encre)
                            Text(Admin.accord(c.journees, "journée") + (c.statut == "suspendu" ? " · suspendu" : "")).font(.caption).foregroundStyle(Theme.gris)
                        }
                    }
                }
            }
            .navigationTitle("Rattacher les données")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { fermer() } } }
            .demandeMotif($motif)
        }
    }
}

/// Les statistiques d'un compte : les écrans de Progrès, sur ses données (lues, jamais écrites).
private struct StatistiquesCompteAdmin: View {
    let modele: ModeleCompteAdmin
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @State private var progres: ModeleProgres?
    @State private var erreur: String?

    var body: some View {
        NavigationStack {
            Group {
                if let progres {
                    ProgresLectureSeule(modele: progres)
                } else if let erreur {
                    ContentUnavailableView(erreur, systemImage: "exclamationmark.triangle")
                } else {
                    ProgressView("Chargement…")
                }
            }
            .navigationTitle("Statistiques de " + modele.compte.nom)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { fermer() } } }
        }
        .task {
            switch await modele.coffreStatistiques() {
            case .failure(let e): erreur = e.texte
            case .success(let coffre):
                if coffre.journees.isEmpty && coffre.seances.isEmpty { erreur = "Aucune journée enregistrée pour ce compte." } else { progres = ModeleProgres(application: application, periode: "tout", coffre: coffre) }
            }
        }
    }
}

/// Progrès sur les données d'un autre compte : les mêmes onglets, sans rien qui modifie.
private struct ProgresLectureSeule: View {
    @Bindable var modele: ModeleProgres

    var body: some View {
        List {
            Section {
                Text(modele.resume).font(.footnote).foregroundStyle(.secondary)
                    .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
                    .listRowBackground(Color.clear)
                Picker("Période", selection: Binding(get: { modele.periode.cle }, set: { modele.choisir(PeriodeProgres(cle: $0)) })) {
                    ForEach(PeriodeProgres.proposees, id: \.cle) { Text($0.libelle).tag($0.cle) }
                }
                Picker("Catégorie de Progrès", selection: $modele.onglet) {
                    ForEach(ModeleProgres.Onglet.allCases) { Text($0.nom).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            switch modele.onglet {
            case .resume:
                if let s = modele.synthese { SectionsResume(resume: s, agir: { _ in }, ouvrir: { _ in }, expliquer: { _ in }) }
            case .corps:
                if let c = modele.corps { SectionsCorps(corps: c) {} mesurer: {} }
            case .repas:
                if let r = modele.repas { SectionsRepas(repas: r) }
            case .cardio:
                if let c = modele.cardio { SectionsProgresCardio(cardio: c) { modele.choisir(sport: $0) } }
            case .muscu:
                if let m = modele.muscu {
                    SectionsProgresMuscu(muscu: m, zones: modele.zones, choisir: { modele.choisir(exercice: $0) }, ouvrirProgramme: { _ in }, zonesPersonnalisees: false, reglerZones: {})
                }
            }
        }
        .listStyle(.insetGrouped)
    }
}

/// La feuille de partage de l'iPhone, pour un fichier.
struct PartageFichier: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [url], applicationActivities: nil) }
    func updateUIViewController(_ c: UIActivityViewController, context: Context) {}
}
