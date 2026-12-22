import SwiftUI
import UIKit
import AskesisCoeur

/// Une bulle : la photo d'un gymbro si elle en a une, sinon son initiale sur une couleur (`bulleGymbro`).
struct BulleGymbro: View {
    let pseudo: String
    var taille: CGFloat = 40
    var avatar: String?
    var cadre: String?

    private static let teintes: [[Color]] = [
        [Color(red: 0.96, green: 0.45, blue: 0.71), Color(red: 0.49, green: 0.23, blue: 0.93)],
        [Color(red: 0.13, green: 0.83, blue: 0.93), Color(red: 0.15, green: 0.39, blue: 0.92)],
        [Color(red: 0.98, green: 0.75, blue: 0.14), Color(red: 0.98, green: 0.45, blue: 0.09)],
        [Color(red: 0.20, green: 0.83, blue: 0.60), Color(red: 0.05, green: 0.58, blue: 0.53)],
        [Color(red: 0.64, green: 0.90, blue: 0.21), Color(red: 0.09, green: 0.64, blue: 0.29)],
        [Color(red: 0.98, green: 0.44, blue: 0.52), Color(red: 0.88, green: 0.11, blue: 0.28)],
        [Color(red: 0.51, green: 0.55, blue: 0.97), Color(red: 0.31, green: 0.27, blue: 0.90)]
    ]

    private var image: UIImage? {
        guard let avatar, let virgule = avatar.firstIndex(of: ","), let d = Data(base64Encoded: String(avatar[avatar.index(after: virgule)...])) else { return nil }
        return UIImage(data: d)
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    LinearGradient(colors: Self.teintes[Gymbro.indiceTeinte(pseudo, parmi: Self.teintes.count)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Text(String(pseudo.prefix(1)).uppercased()).font(.system(size: taille * 0.42, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                }
            }
        }
        .frame(width: taille, height: taille)
        .clipShape(Circle())
        .overlay { if let cadre { Circle().strokeBorder(CadreAvatar.couleur(cadre), lineWidth: max(2, taille * 0.06)).padding(-2) } }
        .accessibilityHidden(true)
    }
}

/// Les cadres d'avatar du passe de saison (`CADRES`).
enum CadreAvatar {
    static func couleur(_ cle: String) -> AngularGradient {
        let c: [Color]
        switch cle {
        case "bronze": c = [Color(red: 0.76, green: 0.47, blue: 0.23), Color(red: 0.91, green: 0.67, blue: 0.43), Color(red: 0.76, green: 0.47, blue: 0.23)]
        case "argent": c = [Color(red: 0.60, green: 0.65, blue: 0.71), Color.white, Color(red: 0.60, green: 0.65, blue: 0.71)]
        case "or": c = [Color(red: 0.88, green: 0.64, blue: 0.17), Color(red: 0.99, green: 0.88, blue: 0.43), Color(red: 0.88, green: 0.64, blue: 0.17)]
        case "neon": c = [Color(red: 0.13, green: 0.83, blue: 0.93), Color(red: 0.96, green: 0.45, blue: 0.71), Color(red: 0.13, green: 0.83, blue: 0.93)]
        default: c = [Color(red: 0.85, green: 0.27, blue: 0.56), Color(red: 0.55, green: 0.36, blue: 0.96), Color(red: 0.13, green: 0.83, blue: 0.93), Color(red: 0.85, green: 0.27, blue: 0.56)]
        }
        return AngularGradient(colors: c, center: .center)
    }
}

/// « Gymbro » : l'activité de mes amis, le classement, mes amis et leurs demandes.
struct EcranGymbro: View {
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var modele: ModeleGymbro?
    @State private var signalement: String?
    @State private var blocage: String?
    @State private var retrait: String?
    @State private var quitterDefi: DefiGymbro?
    @State private var ficheOuverte: String?
    @State private var directOuvert: String?
    @State private var invitation: DuoGymbro?

    var body: some View {
        NavigationStack {
            Group {
                if let modele { contenu(modele) } else { ProgressView() }
            }
            .navigationTitle("Gymbro")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(item: $ficheOuverte) { p in
                if let modele { FicheGymbroVue(modele: modele, pseudo: p) }
            }
            .navigationDestination(item: $directOuvert) { p in
                if let modele { DirectVue(modele: modele, pseudo: p) }
            }
            .sheet(item: $invitation) { inv in FeuilleInvitationDuo(invitation: inv) { application.seanceDemandee = "encours"; fermer() } }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fermer") { fermer() } } }
        }
        .task {
            if modele == nil {
                modele = ModeleGymbro(application: application)
                if demonstration == "gymbro-classement" || demonstration == "gymbro-defi" { modele?.onglet = .classement }
                if demonstration == "gymbro-fiche" { modele?.onglet = .amis }
                if demonstration == "gymbro-direct" { modele?.onglet = .activite }
                if demonstration == "gymbro-amis" { modele?.onglet = .amis }
            }
            if let o = application.ouvrirGymbro { modele?.onglet = o == "classement" ? .classement : .activite; application.ouvrirGymbro = nil }
            await modele?.charger()
            await application.chargerDirect(force: true)
            if demonstration == "gymbro-direct" { directOuvert = "lea.muscu" }
            if demonstration == "gymbro-classement" { await modele?.chargerSeancesAmis() }
            if demonstration == "gymbro-defi" { modele?.ouvrirNouveauDefi() }
            if demonstration == "gymbro-fiche" { ficheOuverte = "lea.muscu" }
        }
        .onAppear { application.directRapide = true }
        .onDisappear { application.directRapide = false }
        .onChange(of: modele?.onglet) { _, onglet in
            if onglet == .classement || onglet == .activite { Task { await modele?.chargerSeancesAmis() } }
        }
    }

    @ViewBuilder
    private func contenu(_ modele: ModeleGymbro) -> some View {
        @Bindable var m = modele
        VStack(spacing: 0) {
            Pastilles(choix: ModeleGymbro.Onglet.allCases.map { o in
                (o, o == .amis && !modele.demandesRecues.isEmpty ? "\(o.libelle) · \(modele.demandesRecues.count)" : o.libelle)
            }, selection: $m.onglet, libelle: "Gymbro")
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            switch modele.onglet {
            case .activite: activite(modele)
            case .classement: classement(modele)
            case .amis: amis(modele)
            }
        }
        .background(Theme.fond.ignoresSafeArea())
        .alert("Gymbro", isPresented: Binding(get: { modele.message != nil && modele.brouillon == nil }, set: { if !$0 { modele.message = nil } })) {
            Button("OK", role: .cancel) { modele.message = nil }
        } message: { Text(modele.message ?? "") }
        .sheet(isPresented: Binding(get: { modele.brouillon != nil }, set: { if !$0 { modele.brouillon = nil } })) { FeuilleNouveauDefi(modele: modele) }
        .confirmationDialog("Quitter ce défi ?", isPresented: Binding(get: { quitterDefi != nil }, set: { if !$0 { quitterDefi = nil } }), titleVisibility: .visible) {
            Button("Quitter", role: .destructive) { if let d = quitterDefi { Task { await modele.quitterLeDefi(d) } }; quitterDefi = nil }
            Button("Annuler", role: .cancel) { quitterDefi = nil }
        } message: { Text("Ton score disparaît du classement.") }
        .confirmationDialog("Signaler ce compte ?", isPresented: Binding(get: { signalement != nil }, set: { if !$0 { signalement = nil } }), titleVisibility: .visible) {
            ForEach(["Contenu inapproprié", "Harcèlement", "Faux compte ou spam", "Autre"], id: \.self) { motif in
                Button(motif) { if let p = signalement { Task { await modele.signaler(p, motif: motif) } }; signalement = nil }
            }
            Button("Annuler", role: .cancel) { signalement = nil }
        } message: { Text("@\(signalement ?? "")") }
        .confirmationDialog("Bloquer @\(blocage ?? "") ?", isPresented: Binding(get: { blocage != nil }, set: { if !$0 { blocage = nil } }), titleVisibility: .visible) {
            Button("Bloquer", role: .destructive) { if let p = blocage { Task { await modele.bloquer(p) } }; blocage = nil }
            Button("Annuler", role: .cancel) { blocage = nil }
        } message: { Text("Vous ne serez plus gymbros, vous ne verrez plus vos séances, et aucune nouvelle demande ne sera possible entre vous.") }
        .confirmationDialog("Retirer @\(retrait ?? "") de tes gymbros ?", isPresented: Binding(get: { retrait != nil }, set: { if !$0 { retrait = nil } }), titleVisibility: .visible) {
            Button("Retirer", role: .destructive) { if let p = retrait { Task { await modele.retirer(p) } }; retrait = nil }
            Button("Annuler", role: .cancel) { retrait = nil }
        } message: { Text("Vous ne verrez plus vos séances l'un de l'autre.") }
    }

    // MARK: Activité

    private func activite(_ modele: ModeleGymbro) -> some View {
        List {
            if let inv = application.invitationDuo() {
                Section {
                    Button { invitation = inv } label: {
                        HStack(spacing: 12) {
                            BulleGymbro(pseudo: inv.pseudo, taille: 36)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("@\(inv.pseudo) t'invite à sa séance").font(.system(size: 14.5, weight: .semibold)).foregroundStyle(.primary)
                                Text(inv.programme?.nom ?? "Séance libre").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("Rejoindre").font(.system(size: 13, weight: .bold)).padding(.horizontal, 12).padding(.vertical, 6).background(Capsule().fill(Pastel.lavande.fort)).foregroundStyle(.white)
                        }
                    }
                }
            }
            if !application.directVisibles.isEmpty {
                Section {
                    ForEach(application.directVisibles) { ami in
                        CarteDirect(ami: ami, avatar: modele.profils[ami.pseudo.lowercased()]?.avatar) { directOuvert = ami.pseudo }
                    }
                } header: { HStack(spacing: 6) { PointDirect(); Text("En ce moment") } }
            }
            if !modele.respectsRecus.isEmpty {
                let noms = Array(NSOrderedSet(array: modele.respectsRecus.map(\.pseudo))) as? [String] ?? []
                let qui = noms.prefix(2).map { "@" + $0 }.joined(separator: ", ") + (noms.count > 2 ? " et \(noms.count - 2) autre\(noms.count > 3 ? "s" : "")" : "")
                Section {
                    HStack(spacing: 10) {
                        Text("💪").font(.title3)
                        Text("**\(modele.respectsRecus.count) respect\(modele.respectsRecus.count > 1 ? "s" : "")** reçu\(modele.respectsRecus.count > 1 ? "s" : "") de \(qui)")
                            .font(.subheadline)
                    }
                }
            }
            if modele.fil == nil {
                Section { Text(modele.charge ? "Le fil de tes gymbros n'est pas disponible pour l'instant." : "Chargement…").font(.callout).foregroundStyle(.secondary) }
            } else if modele.fil!.isEmpty {
                Section {
                    VStack(spacing: 8) {
                        Text(modele.amis.isEmpty ? "Ton fil est vide" : "Rien de neuf pour l'instant").font(.headline)
                        Text(modele.amis.isEmpty ? "Ajoute des gymbros pour voir leurs séances ici et les encourager." : "Aucune séance partagée par tes gymbros ces 14 derniers jours.")
                            .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        Button(modele.amis.isEmpty ? "Ajouter un gymbro" : "Mes gymbros") { modele.onglet = .amis }.buttonStyle(.borderedProminent).tint(Theme.accent)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
            } else {
                ForEach(modele.seancesVisibles) { s in carte(s, modele) }
                if (modele.fil?.count ?? 0) > modele.seancesVisibles.count {
                    Button("Voir plus") { modele.plusDeSeances() }
                }
            }
        }
        .refreshable { await modele.charger(force: true) }
        .onAppear { modele.marquerRespectsVus() }
    }

    private func carte(_ s: SeanceAmi, _ modele: ModeleGymbro) -> some View {
        let r = modele.resume(s), record = modele.record(s)
        return Section {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Button { ficheOuverte = s.pseudo } label: {
                        HStack(spacing: 10) {
                            BulleGymbro(pseudo: s.pseudo, taille: 40, avatar: modele.profils[s.pseudo.lowercased()]?.avatar)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("@" + s.pseudo).font(.system(size: 16, weight: .bold)).foregroundStyle(.primary)
                                Text("\(modele.date(s)) · \(r.titre)").font(.system(size: 12.5)).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    if record != nil { Text("🏆 Record").font(.system(size: 12, weight: .heavy)).foregroundStyle(Pastel.peche.fort) }
                    Menu {
                        Button("Signaler", systemImage: "flag") { signalement = s.pseudo }
                        Button("Bloquer", systemImage: "hand.raised", role: .destructive) { blocage = s.pseudo }
                    } label: { Image(systemName: "ellipsis").foregroundStyle(.secondary).frame(width: 32, height: 32) }
                }
                HStack(spacing: 18) {
                    if r.duree > 0 { stat("\(r.duree)", "min") }
                    stat("\(r.series)", r.series > 1 ? "séries" : "série")
                    if r.volume > 0 { stat(JSONValeur.nombreFr(Double(r.volume), decimales: 0), "kg") }
                    Spacer()
                }
                if !r.muscles.isEmpty { Text(r.muscles.joined(separator: " · ")).font(.system(size: 12.5)).foregroundStyle(.secondary) }
                if let record {
                    Text("A battu son record : **\(record.nom) · \(JSONValeur.nombreFr(record.poids, decimales: 1)) kg × \(record.reps)**").font(.system(size: 13))
                }
                HStack {
                    Button {
                        Task { await modele.basculerRespect(s) }
                    } label: {
                        Label("Respect" + (s.respects > 0 ? " · \(s.respects)" : ""), systemImage: s.monRespect ? "hands.clap.fill" : "hands.clap")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Capsule().fill(s.monRespect ? Theme.corail : Pastel.peche.fond))
                            .foregroundStyle(s.monRespect ? Color.white : Pastel.peche.texte)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(s.monRespect ? .isSelected : [])
                    Spacer()
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func stat(_ v: String, _ u: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(v).font(.system(size: 17, weight: .heavy, design: .rounded)).monospacedDigit()
            Text(u).font(.system(size: 12.5)).foregroundStyle(.secondary)
        }
    }

    // MARK: Classement

    private func classement(_ modele: ModeleGymbro) -> some View {
        @Bindable var m = modele
        let liste = modele.participants()
        return List {
            SectionDefis(modele: modele, quitter: $quitterDefi)
            Section {
                Picker("Classer par", selection: $m.mesure) { ForEach(ModeleGymbro.Mesure.allCases) { Text($0.libelle).tag($0) } }
                    .pickerStyle(.segmented)
            }
            if liste.count < 2 {
                Section {
                    VStack(spacing: 8) {
                        Text(modele.mesure == .saison ? "Saison \(modele.nomDeLaSaison)" : "Le classement t'attend").font(.headline)
                        Text(modele.mesure == .saison && !modele.amis.isEmpty ? "Tes gymbros apparaissent ici dès qu'ils ouvrent l'appli à jour : celui qui a le plus d'XP de la saison mène."
                             : "Invite des amis : chaque semaine, vous verrez qui a soulevé le plus, qui s'est entraîné le plus souvent et qui ne lâche rien.")
                            .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        if modele.amis.isEmpty { Button("Inviter un ami") { modele.onglet = .amis }.buttonStyle(.borderedProminent).tint(Theme.accent) }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
            } else {
                Section {
                    ForEach(Array(liste.enumerated()), id: \.element.id) { i, p in
                        let (v, u) = Gymbro.valeurClassement(p.v, mesure: modele.mesure.rawValue)
                        HStack(spacing: 12) {
                            Text("\(i + 1)").font(.system(size: 16, weight: .heavy, design: .rounded)).frame(width: 26).foregroundStyle(i == 0 ? Pastel.peche.fort : .secondary)
                            BulleGymbro(pseudo: p.pseudo, taille: 38, avatar: p.moi ? nil : modele.profils[p.pseudo.lowercased()]?.avatar, cadre: p.cadre)
                            Text(p.moi ? "Toi" : "@" + p.pseudo).font(.system(size: 16, weight: p.moi ? .heavy : .semibold))
                            Spacer()
                            Text("\(v) \(u)").font(.system(size: 15, weight: .bold)).monospacedDigit()
                        }
                        .listRowBackground(p.moi ? Pastel.peche.fond : nil)
                        .accessibilityElement(children: .combine)
                    }
                } footer: {
                    if let defi = Gymbro.defi(liste, mesure: modele.mesure.rawValue) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(texteEnGras(defi)).font(.callout).foregroundStyle(.primary)
                            Text(modele.periodeClassement).font(.footnote).foregroundStyle(.secondary)
                        }
                        .padding(.top, 6)
                    }
                }
            }
        }
        .refreshable { await modele.charger(force: true) }
    }

    // MARK: Mes gymbros

    private func amis(_ modele: ModeleGymbro) -> some View {
        List {
            Section {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Chercher un nom d'utilisateur", text: Binding(get: { modele.recherche }, set: { t in Task { await modele.rechercher(t) } }))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                ForEach(modele.resultats, id: \.self) { pseudo in
                    HStack(spacing: 12) {
                        BulleGymbro(pseudo: pseudo, taille: 38, avatar: modele.profils[pseudo.lowercased()]?.avatar)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("@" + pseudo).font(.system(size: 16, weight: .semibold))
                            Text(modele.etatRecherche(pseudo)).font(.system(size: 12.5)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        let l = modele.lien(pseudo)
                        if l == nil { Button("Ajouter") { Task { await modele.demander(pseudo) } }.buttonStyle(.borderedProminent).tint(Theme.accent).controlSize(.small) }
                        else if let l, l.recue && !l.acceptee { Button("Accepter") { Task { await modele.repondre(pseudo, accepter: true) } }.buttonStyle(.borderedProminent).tint(Theme.accent).controlSize(.small) }
                    }
                }
            } header: { Text("Ajouter un gymbro") }
            if !modele.demandesRecues.isEmpty {
                Section {
                    ForEach(modele.demandesRecues) { l in
                        HStack(spacing: 12) {
                            BulleGymbro(pseudo: l.pseudo, taille: 38)
                            Text("@" + l.pseudo).font(.system(size: 16, weight: .semibold))
                            Spacer()
                            Button("Accepter") { Task { await modele.repondre(l.pseudo, accepter: true) } }.buttonStyle(.borderedProminent).tint(Theme.accent).controlSize(.small)
                            Button("Refuser") { Task { await modele.repondre(l.pseudo, accepter: false) } }.buttonStyle(.bordered).controlSize(.small)
                        }
                    }
                } header: { Text("Demandes reçues") }
            }
            Section {
                if modele.amis.isEmpty { Text("Aucun gymbro pour l'instant.").font(.callout).foregroundStyle(.secondary) }
                ForEach(modele.amis) { l in
                    let p = modele.profils[l.pseudo.lowercased()]
                    HStack(spacing: 12) {
                        Button { ficheOuverte = l.pseudo } label: {
                            HStack(spacing: 12) {
                                BulleGymbro(pseudo: l.pseudo, taille: 42, avatar: p?.avatar)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("@" + l.pseudo).font(.system(size: 16, weight: .semibold)).foregroundStyle(.primary)
                                    if let bio = p?.bio, !bio.isEmpty { Text(bio).font(.system(size: 12.5)).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading) }
                                }
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Menu {
                            Button("Signaler", systemImage: "flag") { signalement = l.pseudo }
                            Button("Bloquer", systemImage: "hand.raised", role: .destructive) { blocage = l.pseudo }
                            Button("Retirer", systemImage: "person.badge.minus", role: .destructive) { retrait = l.pseudo }
                        } label: { Image(systemName: "ellipsis").foregroundStyle(.secondary).frame(width: 36, height: 36).contentShape(Rectangle()) }
                    }
                }
            } header: { Text("Mes gymbros · \(modele.amis.count)") }
            if !modele.envoyees.isEmpty {
                Section {
                    ForEach(modele.envoyees) { l in
                        HStack(spacing: 12) {
                            BulleGymbro(pseudo: l.pseudo, taille: 38)
                            Text("@" + l.pseudo).font(.system(size: 16, weight: .semibold))
                            Spacer()
                            Button("Annuler") { Task { await modele.retirer(l.pseudo) } }.buttonStyle(.bordered).controlSize(.small)
                        }
                    }
                } header: { Text("Demandes envoyées") }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .refreshable { await modele.charger(force: true) }
    }

    /// Le texte avec ce qui est entre `<b>` en gras.
    private func texteEnGras(_ html: String) -> AttributedString {
        ConstatCoach(cle: "", prio: 0, icone: "", texte: html, action: nil).segments.reduce(into: AttributedString()) { r, s in
            var a = AttributedString(s.texte)
            if s.gras { a.inlinePresentationIntent = .stronglyEmphasized }
            r.append(a)
        }
    }
}
