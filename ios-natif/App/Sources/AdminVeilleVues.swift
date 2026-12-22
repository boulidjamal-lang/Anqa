import SwiftUI
import UIKit
import Charts
import AskesisCoeur

/// Une feuille de l'Administration : son titre, « Fermer ».
struct CadreFeuilleAdmin<Contenu: View>: View {
    let titre: String
    @ViewBuilder let contenu: () -> Contenu
    @Environment(\.dismiss) private var fermer

    var body: some View {
        NavigationStack {
            contenu()
                .navigationTitle(titre)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { fermer() } } }
        }
    }
}

/// « Tableau de bord » (`rendreTableauAdmin`) : les actifs du jour, 30 jours d'activité, la semaine.
struct FeuilleTableauAdmin: View {
    let modele: ModeleAdmin
    @State private var choisi: String?

    var body: some View {
        CadreFeuilleAdmin(titre: "Tableau de bord") {
            List {
                if let t = modele.tableau {
                    Section {
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text("\(t.actifsJour)").font(.system(size: 48, weight: .bold, design: .rounded)).monospacedDigit()
                            VStack(alignment: .leading, spacing: 2) {
                                Text((t.actifsJour > 1 ? "actifs" : "actif") + " aujourd’hui").font(.headline)
                                Text("\(t.actifs7j) sur 7 jours · " + Admin.accord(t.comptes, "compte")).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Section {
                        GraphiqueActifs(jours: t.parJour, choisi: $choisi)
                    } header: { Text("Comptes actifs par jour") } footer: { Text("30 jours · touche une barre") }
                    Section {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(t.tuiles) { TuileTableauAdmin(tuile: $0) }
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                    if !t.usage.isEmpty {
                        Section {
                            ForEach(t.usage.indices, id: \.self) { i in
                                let u = t.usage[i]
                                HStack(spacing: 10) {
                                    Text(u.nom).font(.footnote).frame(width: 96, alignment: .leading)
                                    GeometryReader { g in
                                        Capsule().fill(Theme.accent.opacity(0.85))
                                            .frame(width: max(4, g.size.width * 0.78 * CGFloat(u.n) / CGFloat(max(1, t.actifs7j))))
                                    }
                                    .frame(height: 10)
                                    Text("\(u.n)").font(.footnote.weight(.semibold)).monospacedDigit()
                                }
                            }
                        } header: { Text("Utilisé sur 7 jours") } footer: { Text("comptes, sur \(t.actifs7j) actifs") }
                    }
                } else {
                    Text(modele.tableauErreur == "sql" ? "Le tableau de bord arrive avec le SQL « Administration » (Serveur et SQL)."
                         : modele.tableauErreur != nil ? "Tableau de bord indisponible pour le moment." : "Chargement…").foregroundStyle(.secondary)
                }
            }
            .listStyle(.insetGrouped)
            .task { await modele.rechargerTableau() }
            .refreshable { await modele.rechargerTableau() }
        }
    }
}

private struct TuileTableauAdmin: View {
    let tuile: TableauAdmin.Tuile

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(tuile.titre).font(.caption.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1)
            HStack(spacing: 5) {
                if tuile.direct { Circle().fill(Theme.accent).frame(width: 8, height: 8) }
                Text(tuile.valeur).font(.system(size: 24, weight: .bold, design: .rounded)).monospacedDigit()
            }
            Text(tuile.sous).font(.caption2).foregroundStyle(tuile.sens > 0 ? Theme.accent : tuile.sens < 0 ? Theme.alerte : Theme.gris).lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
        .padding(12)
        .carteOlive(14)
        .accessibilityElement(children: .combine)
    }
}

/// 30 colonnes fines, une seule série (le titre la nomme) ; toucher une colonne affiche sa valeur.
private struct GraphiqueActifs: View {
    let jours: [TableauAdmin.Jour]
    @Binding var choisi: String?

    var body: some View {
        let selection = jours.first { $0.jour == choisi } ?? jours.last
        VStack(alignment: .leading, spacing: 6) {
            if let s = selection { Text(Admin.bulleJour(s)).font(.caption.weight(.semibold)).foregroundStyle(.secondary) }
            Chart(jours) { j in
                BarMark(x: .value("Jour", j.jour), y: .value("Actifs", j.n), width: .ratio(0.7))
                    .foregroundStyle(j.jour == selection?.jour ? Theme.accent : Theme.accent.opacity(0.45))
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3))
            }
            .chartXAxis(.hidden)
            .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) }
            .chartOverlay { proxy in
                GeometryReader { _ in
                    Rectangle().fill(Color.clear).contentShape(Rectangle())
                        .glisserDeCote { x, _ in if let j: String = proxy.value(atX: x) { choisi = j } }
                        .onTapGesture(coordinateSpace: .local) { p in if let j: String = proxy.value(atX: p.x) { choisi = j } }
                }
            }
            .frame(height: 150)
            .accessibilityLabel("Comptes actifs par jour sur \(jours.count) jours")
        }
    }
}

/// « Signalements » (`chargerSignalementsAdmin`) : à traiter (sous 24 h), ou classés.
struct FeuilleSignalementsAdmin: View {
    @State private var modele: ModeleSignalementsAdmin
    let voirCompte: (String) -> Void
    @State private var motif: DemandeMotif?
    @State private var message: String?

    init(modele: ModeleSignalementsAdmin, voirCompte: @escaping (String) -> Void) {
        _modele = State(initialValue: modele)
        self.voirCompte = voirCompte
    }

    var body: some View {
        CadreFeuilleAdmin(titre: "Signalements") {
            List {
                Section {
                    Picker("Signalements", selection: $modele.classes) {
                        Text("À traiter" + (modele.admin.signalementsEnAttente > 0 ? " · \(modele.admin.signalementsEnAttente)" : "")).tag(false)
                        Text("Classés").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                } footer: { Text("L'appli promet à qui signale une vérification sous 24 h.") }
                if let m = modele.message { Text(m).foregroundStyle(.secondary) }
                ForEach(modele.liste) { s in
                    Section { CarteSignalementAdmin(modele: modele, signalement: s, voirCompte: voirCompte, motif: $motif, message: $message) }
                }
            }
            .listStyle(.insetGrouped)
            .task(id: modele.classes) { await modele.charger() }
            .demandeMotif($motif)
            .messageAdmin($message)
        }
    }
}

private struct CarteSignalementAdmin: View {
    let modele: ModeleSignalementsAdmin
    let signalement: SignalementAdmin
    let voirCompte: (String) -> Void
    @Binding var motif: DemandeMotif?
    @Binding var message: String?

    var body: some View {
        let s = signalement
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                BulleGymbro(pseudo: s.ciblePseudo ?? "?", taille: 44, avatar: s.cibleAvatar)
                VStack(alignment: .leading, spacing: 2) {
                    Text(modele.titre(s)).font(.subheadline.weight(.semibold))
                    Text(modele.sousTitre(s)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if s.cibleNb > 1 { PuceAdminVue(puce: PuceAdmin("\(s.cibleNb)e fois", "alerte")) }
                if s.cibleStatut == "suspendu" { PuceAdminVue(puce: PuceAdmin("Suspendu", "attention")) }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Motif").font(.caption2).foregroundStyle(.secondary)
                Text(s.motif ?? "Non précisé").font(.subheadline.weight(.semibold))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Ce que voient ses gymbros").font(.caption2).foregroundStyle(.secondary)
                Text(modele.profil(s)).font(.footnote)
            }
            HStack(spacing: 8) {
                if modele.compteConnu(s) { Button("Voir le compte") { voirCompte(s.cible) }.buttonStyle(.bordered) }
                if !s.traite {
                    if modele.suspendable(s) {
                        Button("Suspendre", role: .destructive) {
                            motif = DemandeMotif(question: modele.admin.questionSuspendre(s.cible), propose: modele.motifPropose(s)) { m in message = await modele.suspendre(s, motif: m) }
                        }
                        .buttonStyle(.bordered)
                    }
                    Button("Classer") { Task { message = await modele.classer(s) } }.buttonStyle(.bordered)
                }
            }
            .controlSize(.small)
        }
        .padding(.vertical, 4)
    }
}

/// « Erreurs » (`rendreErreursAdmin`) : regroupées par message, 24 h, 7 ou 30 jours.
struct FeuilleErreursAdmin: View {
    @State private var modele: ModeleErreursAdmin
    @State private var message: String?
    @State private var ouvert: String?

    init(modele: ModeleErreursAdmin) { _modele = State(initialValue: modele) }

    var body: some View {
        CadreFeuilleAdmin(titre: "Erreurs") {
            List {
                Section {
                    Picker("Période", selection: $modele.jours) {
                        Text("24 h").tag(1)
                        Text("7 jours").tag(7)
                        Text("30 jours").tag(30)
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                } header: {
                    Text(modele.filtreCompte ?? "Tous les comptes")
                } footer: {
                    Text(modele.message ?? modele.resume)
                }
                ForEach(modele.groupes) { g in
                    Section { CarteErreursAdmin(modele: modele, groupe: g, ouvert: $ouvert, message: $message) }
                }
                Section {} footer: { Text("Seuls partent l'erreur, l'écran, l'appareil et la version : jamais les repas ni les séances. Effacées après 30 jours.") }
            }
            .listStyle(.insetGrouped)
            .task(id: modele.jours) { await modele.charger() }
            .messageAdmin($message)
        }
    }
}

private struct CarteErreursAdmin: View {
    let modele: ModeleErreursAdmin
    let groupe: GroupeErreurs
    @Binding var ouvert: String?
    @Binding var message: String?

    var body: some View {
        let g = groupe, estOuvert = ouvert == g.id
        Button {
            withAnimation(.snappy) { ouvert = estOuvert ? nil : g.id }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Text("×\(g.ouvertes.count)").font(.subheadline.weight(.bold)).foregroundStyle(Theme.alerte).monospacedDigit()
                VStack(alignment: .leading, spacing: 3) {
                    Text(modele.titre(g)).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.encre).multilineTextAlignment(.leading)
                    Text(modele.sousTitre(g)).font(.caption).foregroundStyle(Theme.gris)
                }
                Spacer()
                Image(systemName: estOuvert ? "chevron.up" : "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Theme.gris)
            }
        }
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(modele.appareils(g), id: \.self) { PuceAdminVue(puce: PuceAdmin($0)) }
                if let a = modele.ancienne(g) { PuceAdminVue(puce: PuceAdmin(a, "attention")) }
            }
        }
        if estOuvert {
            ForEach(Array(modele.occurrences(g).enumerated()), id: \.offset) { _, o in
                HStack(alignment: .firstTextBaseline) {
                    Text(o.qui).font(.caption.weight(.semibold))
                    Text(o.ou.isEmpty ? "" : "· " + o.ou).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    Spacer()
                    Text(o.quand).font(.caption2).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 8) {
                Button("Copier le détail") {
                    UIPasteboard.general.string = modele.detail(g)
                    message = "Détail copié : colle-le dans une conversation pour en trouver la cause."
                }
                Button("Marquer réglé") { Task { message = await modele.regler(g) } }
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }
}

/// « Serveur et SQL » (`rendreServeurAdmin`) : chaque SQL est-il en place, et cet iPhone.
struct FeuilleServeurAdmin: View {
    let modele: ModeleAdmin
    @Environment(Application.self) private var application

    var body: some View {
        CadreFeuilleAdmin(titre: "Serveur et SQL") {
            List {
                if let e = modele.serveur {
                    Section {
                        HStack(spacing: 12) {
                            let b = e.bilan
                            Image(systemName: b.injoignable ? "wifi.slash" : b.points > 0 ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                .font(.title2)
                                .foregroundStyle(b.injoignable ? Theme.gris : b.points > 0 ? Color.orange : Theme.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(e.titre).font(.headline)
                                Text(e.sous(maintenant: application.maintenant.timeIntervalSince1970 * 1000)).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Section {
                        ForEach(EtatServeurAdmin.scripts) { s in
                            DisclosureGroup {
                                Text(s.texte).font(.footnote).foregroundStyle(.secondary)
                            } label: {
                                HStack(spacing: 10) {
                                    Text("\(s.numero)").font(.caption.weight(.bold)).frame(width: 22, height: 22).background(Circle().fill(Theme.creux))
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(s.titre).font(.subheadline.weight(.semibold))
                                        Text(s.sous).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                                    }
                                    Spacer(minLength: 6)
                                    let etat = e.etat(s.cle)
                                    EtatAdminVue(sorte: etat.sorte, texte: etat.texte)
                                }
                            }
                        }
                    } header: { Text("SQL, à passer dans l'ordre") } footer: {
                        Text("Touche une ligne pour voir ce que fait son SQL. Les scripts se copient depuis le site (Administration › Serveur et SQL) : relancer un script ne rouvre jamais l'accès aux données.")
                    }
                    Section("Fonctions serveur et ce téléphone") {
                        if application.iaEnLigneCoupee {
                            LigneEtatServeur(symbole: "sparkles", titre: "IA en ligne (Gemini)", sous: "Coupée dans l'app : Apple Intelligence ou Gemma répondent sur l'iPhone",
                                             sorte: .ok, texte: "Coupée")
                        } else {
                            LigneEtatServeur(symbole: "sparkles", titre: "IA (fonction serveur)", sous: e.iaServeur == true ? "La clé Gemini reste sur le serveur" : "Pas de réponse de la fonction serveur",
                                             sorte: e.iaServeur == true ? .ok : .attention, texte: e.iaServeur == true ? "En ligne" : "Absente")
                        }
                        LigneEtatServeur(symbole: "info.circle", titre: "Version du " + Admin.libelleVersion(Application.versionAppli, court: false), sous: "Celle de ce téléphone", sorte: .ok, texte: "À jour")
                        let derniere = application.derniereSynchroReussie
                        let attente = application.journeesEnAttente
                        LigneEtatServeur(symbole: "arrow.triangle.2.circlepath", titre: "Synchro " + Admin.depuis(derniere.map { $0 * 1000 } ?? 0, maintenant: application.maintenant.timeIntervalSince1970 * 1000),
                                         sous: attente > 0 ? Admin.accord(attente, "journée pas encore envoyée", "journées pas encore envoyées") : "Rien en attente",
                                         sorte: derniere.map { application.maintenant.timeIntervalSince1970 - $0 < 86_400 } == true ? .ok : .attention,
                                         texte: derniere.map { application.maintenant.timeIntervalSince1970 - $0 < 86_400 } == true ? "OK" : "À vérifier")
                        LigneEtatServeur(symbole: "wifi.slash", titre: "Hors ligne", sous: "Données gardées sur l’iPhone", sorte: .ok, texte: "Prêt")
                    }
                } else {
                    Text("Vérification…").foregroundStyle(.secondary)
                }
                Section { Button("Relancer le bilan") { Task { await modele.verifierServeur(force: true) } } }
            }
            .listStyle(.insetGrouped)
            .task { await modele.verifierServeur(force: true) }
        }
    }
}

private struct LigneEtatServeur: View {
    let symbole: String
    let titre: String
    let sous: String
    let sorte: EtatAdmin
    let texte: String

    var body: some View {
        HStack {
            LibelleReglage(symbole: symbole, couleurs: Degrade.gris, titre: titre, precision: sous)
            Spacer(minLength: 6)
            EtatAdminVue(sorte: sorte, texte: texte)
        }
    }
}
