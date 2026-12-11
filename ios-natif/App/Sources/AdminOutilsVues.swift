import SwiftUI
import AskesisCoeur

/// « Journal des actions » (`rendreJournal`) : tout, mes actions, celles des utilisateurs ; le détail au toucher.
struct FeuilleJournalAdmin: View {
    @State private var modele: ModeleJournalAdmin
    @State private var ouverte: String?

    init(modele: ModeleJournalAdmin) { _modele = State(initialValue: modele) }

    var body: some View {
        CadreFeuilleAdmin(titre: modele.titre) {
            List {
                Section {
                    Picker("Journal", selection: $modele.filtre) {
                        ForEach(ModeleJournalAdmin.Filtre.allCases) { Text($0.nom).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                if let m = modele.message {
                    Text(m).foregroundStyle(.secondary)
                } else if modele.affichees.isEmpty {
                    Text(modele.vide).foregroundStyle(.secondary)
                } else {
                    ForEach(modele.affichees) { e in EntreeJournalVue(modele: modele, entree: e, ouverte: $ouverte) }
                }
            }
            .listStyle(.insetGrouped)
            .task { await modele.charger() }
            .refreshable { await modele.charger() }
        }
    }
}

private struct EntreeJournalVue: View {
    let modele: ModeleJournalAdmin
    let entree: EntreeJournal
    @Binding var ouverte: String?

    var body: some View {
        let e = entree, estOuverte = ouverte == e.id
        Button {
            withAnimation(.snappy) { ouverte = estOuverte ? nil : e.id }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: estOuverte ? "chevron.down" : "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(Color.secondary)
                    Text(Admin.libelleAction(e.action)).font(.subheadline.weight(.semibold)).foregroundStyle(Color.primary).multilineTextAlignment(.leading)
                    Spacer(minLength: 6)
                    Text(modele.date(e)).font(.caption2).foregroundStyle(Color.secondary).monospacedDigit()
                }
                Text(Admin.resumeEntree(e)).font(.caption).foregroundStyle(Color.secondary).multilineTextAlignment(.leading)
                if estOuverte {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(modele.lignes(e).enumerated()), id: \.offset) { _, l in
                            HStack(alignment: .top, spacing: 8) {
                                Text(l.0).font(.caption2.weight(.semibold)).foregroundStyle(Color.secondary).frame(width: 110, alignment: .leading)
                                Text(l.1).font(.caption2).foregroundStyle(Color.primary).textSelection(.enabled).multilineTextAlignment(.leading)
                            }
                        }
                    }
                    .padding(.top, 4)
                }
            }
        }
        .accessibilityAddTraits(.isButton)
    }
}

/// « IA » : la fonction serveur « ia » (la clé Gemini reste sur le serveur, rien à saisir ici) et l'état du compte.
struct FeuilleIAAdmin: View {
    let modele: ModeleAdmin
    @Environment(Application.self) private var application
    @State private var verifie = false

    var body: some View {
        CadreFeuilleAdmin(titre: "IA") {
            List {
                Section {
                    let etat = application.clientIA?.etat
                    HStack {
                        LibelleReglage(symbole: "sparkles", couleurs: Degrade.violet, titre: "Fonction serveur « ia »",
                                       precision: etat?.pret == true ? "La clé Gemini reste sur le serveur" : verifie ? "Pas de réponse : l'IA n'est pas en place" : "Vérification…")
                        Spacer(minLength: 6)
                        if verifie { EtatAdminVue(sorte: etat?.pret == true ? .ok : .attention, texte: etat?.pret == true ? "En ligne" : "Absente") }
                    }
                    if let r = etat?.restant {
                        LibelleReglage(symbole: "gauge.with.dots.needle.33percent", couleurs: Degrade.bleu, titre: "Essais restants ce mois", precision: "\(r) sur \(ClientIA.essaisGratuits) pour ton compte")
                    } else if etat?.pret == true {
                        LibelleReglage(symbole: "infinity", couleurs: Degrade.bleu, titre: "Essais", precision: etat?.pro == true ? "Sans limite (Pro)" : "Sans limite")
                    }
                } footer: {
                    Text("La clé Gemini vit dans les secrets du serveur (GEMINI_API_KEY) : elle n'est jamais dans l'app ni dans un compte. Une fois la fonction « ia » en place, l'IA s'ouvre à tous les comptes.")
                }
            }
            .listStyle(.insetGrouped)
            .task {
                await application.clientIA?.verifierEtat()
                verifie = true
            }
        }
    }
}

/// « Maintenance » : unités g/ml, doublons d'aliments, copies d'aliments de la base.
struct FeuilleMaintenanceAdmin: View {
    let modele: ModeleAdmin
    @State private var maintenance: ModeleMaintenanceAdmin?
    @State private var confirmation: DemandeConfirmation?
    @State private var message: String?
    @State private var doublons = false

    var body: some View {
        CadreFeuilleAdmin(titre: "Maintenance") {
            List {
                if let m = maintenance {
                    Section {
                        Button {
                            confirmation = DemandeConfirmation(question: ModeleMaintenanceAdmin.questionUnites) { message = await m.corrigerUnites() }
                        } label: {
                            LigneVers(symbole: "drop.fill", couleurs: Degrade.cyan, titre: m.avancement ?? "Corriger les unités g/ml", precision: "Boissons encore en grammes, sur les journées de tous les comptes")
                        }
                        .disabled(m.avancement != nil)
                        Button { doublons = true } label: {
                            LigneVers(symbole: "square.on.square", couleurs: Degrade.orange, titre: "Analyser les doublons d'aliments", precision: "Toute la base et les aliments partagés : identiques, mêmes noms, noms proches")
                        }
                        Button {
                            Task {
                                guard let copies = await m.chercherCopies() else { return }
                                confirmation = DemandeConfirmation(question: m.questionCopies(copies), bouton: "Retirer", destructif: true) { await m.retirerCopies(copies) }
                            }
                        } label: {
                            LigneVers(symbole: "sparkles.rectangle.stack", couleurs: Degrade.vert, titre: "Retirer les copies d'aliments de la base", precision: "Aliments en attente déjà présents dans la base commune")
                        }
                    } footer: {
                        if let n = m.noteCopies { Text(n) }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .task { if maintenance == nil { maintenance = ModeleMaintenanceAdmin(admin: modele) } }
            .confirmationAdmin($confirmation)
            .messageAdmin($message)
            .sheet(isPresented: $doublons) { FeuilleDoublonsAdmin(modele: ModeleDoublonsAdmin(admin: modele)) }
        }
    }
}

/// « Doublons d'aliments » (`dessinerDoublonsAliments`) : le bilan, la fusion des doublons aux mêmes valeurs, les
/// familles à vérifier, chaque ligne retirable à la main.
struct FeuilleDoublonsAdmin: View {
    @State private var modele: ModeleDoublonsAdmin
    @State private var confirmation: DemandeConfirmation?
    @State private var message: String?

    init(modele: ModeleDoublonsAdmin) { _modele = State(initialValue: modele) }

    var body: some View {
        CadreFeuilleAdmin(titre: "Doublons d'aliments") {
            List {
                Section { Text(modele.etat).font(.footnote) }
                if modele.lu {
                    let surs = modele.surs
                    if !surs.isEmpty {
                        Section {
                            Button(modele.texteFusion) {
                                let quoi = Admin.accord(surs.count, "doublon aux mêmes valeurs", "doublons aux mêmes valeurs") + " (un aliment de chaque famille est gardé)"
                                if let q = modele.question(surs, quoi: quoi, avertissement: "") {
                                    confirmation = DemandeConfirmation(question: q, bouton: "Retirer", destructif: true) { message = await modele.retirer(surs) }
                                }
                            }
                            .buttonStyle(.borderedProminent)
                        } footer: { Text(ModeleDoublonsAdmin.noteFusion) }
                    }
                    ForEach(Array(modele.familles().enumerated()), id: \.offset) { _, f in
                        Section(f.titre) {
                            ForEach(f.groupes.prefix(400)) { g in CarteDoublon(modele: modele, groupe: g, confirmation: $confirmation, message: $message) }
                            if f.groupes.count > 400 { Text("… et " + JSONValeur.nombreFr(Double(f.groupes.count - 400), decimales: 0) + " autres familles.").font(.footnote).foregroundStyle(.secondary) }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .task { if !modele.lu { await modele.analyser() } }
            .confirmationAdmin($confirmation)
            .messageAdmin($message)
        }
    }
}

private struct CarteDoublon: View {
    let modele: ModeleDoublonsAdmin
    let groupe: GroupeDoublons
    @Binding var confirmation: DemandeConfirmation?
    @Binding var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(groupe.lignes.enumerated()), id: \.element.id) { i, l in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(l.nom).font(.footnote.weight(i == 0 ? .bold : .regular))
                        Text(AdminAliments.meta(l, gardee: i == 0)).font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    if modele.retirable(l, dans: groupe) {
                        Button("Retirer") {
                            if let q = modele.question([l], quoi: "« " + l.nom + " »", avertissement: modele.avertissement(l, dans: groupe)) {
                                confirmation = DemandeConfirmation(question: q, bouton: "Retirer", destructif: true) { message = await modele.retirer([l]) }
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        .accessibilityLabel("Retirer « " + l.nom + " »")
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }
}
