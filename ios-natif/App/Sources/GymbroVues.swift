import SwiftUI
import UIKit
import AskesisCoeur

/// Une bulle : la photo d'un gymbro si elle en a une, sinon son initiale sur une couleur (`bulleGymbro`).
struct BulleGymbro: View {
    let pseudo: String
    var taille: CGFloat = 40
    var avatar: String?
    var cadre: String?

    /// Sans photo : une terre par personne, du sable foncé à l'encre.
    private static let teintes: [[Color]] = [(0x9A8768, 0x6C5B42), (0x8B8072, 0x5A5146), (0x9C7B5A, 0x69503A), (0x6F675E, 0x423C36),
                                             (0xA08B62, 0x74613F), (0x7F6A5C, 0x524239), (0x8D8374, 0x625849)].map { a, b in
        [Color(uiColor: UIColor(hexa: a)), Color(uiColor: UIColor(hexa: b))]
    }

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

/// Mes gymbros en haut de Séance : « Gymbros » (leur activité, le classement et les défis ; les demandes reçues en pastille), un rond
/// par ami, cerclé d'olive pendant qu'il s'entraîne, puis « Ajouter ». Toucher un ami ouvre sa séance en direct, sinon sa fiche.
struct RangeeGymbros: View {
    let ouvrir: (OuvertureGymbro) -> Void
    @Environment(Application.self) private var application
    @Environment(\.scenePhase) private var phase

    private static let taille: CGFloat = 54

    var body: some View {
        let amis = application.rondsGymbros, demandes = application.gymbroDemandes
        let recues = demandes > 0 ? "\(demandes) demande\(demandes > 1 ? "s" : "")" : ""
        ScrollView(.horizontal, showsIndicators: false) {
            // Jusqu'à trois amis, tout tient à l'écran ; au-delà, un rond coupé au bord dit que la rangée défile.
            HStack(alignment: .top, spacing: amis.count > 3 ? 14 : 23) {
                rond("Gymbros", recues, Theme.accent, dit: "Gymbros" + (demandes > 0 ? ", \(recues) à accepter" : "")) {
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(Theme.encre)
                        .frame(width: Self.taille, height: Self.taille)
                        .background(Theme.carte, in: Circle())
                        .background(Circle().fill(Theme.ombreCarte).offset(y: 3))
                        .overlay(alignment: .topTrailing) { if demandes > 0 { PastilleNombre(demandes).offset(x: 3, y: -3) } }
                } toucher: { ouvrir(demandes > 0 ? .amis : .activite) }
                ForEach(amis) { ami in
                    rond(ami.pseudo, ami.quand, ami.enSeance ? Theme.oliveTexte : Theme.gris,
                         dit: ami.pseudo + (ami.enSeance ? ", en séance" : ami.quand.isEmpty ? "" : ", dernière séance \(ami.quand)"), debord: 14) {
                        BulleGymbro(pseudo: ami.pseudo, taille: Self.taille - 9, avatar: ami.photo)
                            .frame(width: Self.taille, height: Self.taille)
                            .overlay { Circle().strokeBorder(ami.enSeance ? Theme.olive : Pastel.sable.ombre, lineWidth: ami.enSeance ? 3 : 1.5) }
                    } toucher: { ouvrir(ami.enSeance ? .direct(ami.pseudo) : .fiche(ami.pseudo)) }
                }
                rond("Ajouter", "", Theme.gris, dit: "Ajouter un gymbro") {
                    Image(systemName: "plus")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(Theme.encre)
                        .frame(width: Self.taille, height: Self.taille)
                        .overlay { Circle().strokeBorder(Theme.gris.opacity(0.55), style: StrokeStyle(lineWidth: 1.8, dash: [4.2, 4.2])) }
                } toucher: { ouvrir(.ajouter) }
            }
            .padding(.top, 9)
            // Dernière ligne de sa section : la liste en coupe les coins du bas en arrondi, et mangeait le début de « 1 demande ».
            .padding(.bottom, 18)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .animation(.snappy, value: amis)
        .task(id: "\(phase == .active) \(application.gymbroAmis)") {
            if phase == .active { await application.chargerRondsGymbros() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Mes gymbros")
    }

    /// Un rond, son nom et ce qu'il y a à en dire. Pour un ami, ils sont un peu plus larges que lui, sans l'écarter de ses voisins ; aux
    /// deux bouts de la rangée, ils gardent sa largeur : la liste coupe ce qui dépasse sur les côtés.
    private func rond(_ nom: String, _ sous: String, _ couleur: Color, dit: String, debord: CGFloat = 0, @ViewBuilder dessin: () -> some View, toucher: @escaping () -> Void) -> some View {
        Button(action: toucher) {
            VStack(spacing: 0) {
                dessin()
                Text(nom)
                    .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.encre)
                    .padding(.top, 4)
                Text(sous.isEmpty ? " " : sous)
                    .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(couleur)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(width: Self.taille + debord)
            .frame(width: Self.taille)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(dit)
    }
}

/// « Gymbro » : l'activité de mes amis, le classement, mes amis et leurs demandes.
struct EcranGymbro: View {
    /// Ce qu'il montre en s'ouvrant.
    var ouvrir: OuvertureGymbro = .activite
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
    /// Le champ qui cherche un nom, sous le doigt quand on vient ajouter un gymbro.
    @FocusState private var chercheUnNom: Bool

    var body: some View {
        NavigationStack {
            Group {
                if let modele { contenu(modele) } else { AttenteDePage() }
            }
            .navigationTitle("Gymbro")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(item: $ficheOuverte) { p in
                if let modele { FicheGymbroVue(modele: modele, pseudo: p).toolbar { boutonFermer } }
            }
            .navigationDestination(item: $directOuvert) { p in
                if let modele { DirectVue(modele: modele, pseudo: p).toolbar { boutonFermer } }
            }
            .sheet(item: $invitation) { inv in FeuilleInvitationDuo(invitation: inv) { application.seanceDemandee = "encours"; fermer() } }
            .toolbar { boutonFermer }
        }
        .annoncesDesGymbros()
        .task {
            if modele == nil {
                modele = ModeleGymbro(application: application, ouvrir: ouvrir)
                switch ouvrir {
                case .fiche(let p): ficheOuverte = p
                case .direct(let p): directOuvert = p
                default: break
                }
                if demonstration == "gymbro-classement" || demonstration == "gymbro-defi" { modele?.onglet = .classement }
                if demonstration == "gymbro-fiche" { modele?.onglet = .amis }
                if demonstration == "gymbro-direct" { modele?.onglet = .activite }
                if demonstration == "gymbro-amis" { modele?.onglet = .amis }
            }
            await modele?.charger()
            await application.chargerDirect(force: true)
            if demonstration == "gymbro-direct" { directOuvert = "lea.muscu" }
            if demonstration == "gymbro-classement" { await modele?.chargerSeancesAmis() }
            if demonstration == "gymbro-defi" { modele?.ouvrirNouveauDefi() }
            if demonstration == "gymbro-fiche" { ficheOuverte = "lea.muscu" }
        }
        .task {
            // La feuille d'abord ouverte, puis le clavier : ensemble, iOS perd le second.
            guard ouvrir == .ajouter else { return }
            try? await Task.sleep(for: .milliseconds(550))
            chercheUnNom = true
        }
        .onAppear { application.directRapide = true }
        .onDisappear { application.directRapide = false }
        .onChange(of: modele?.onglet) { _, onglet in
            if onglet == .classement || onglet == .activite { Task { await modele?.chargerSeancesAmis() } }
        }
    }

    private var boutonFermer: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) { Button("Fermer") { fermer() } }
    }

    @ViewBuilder
    private func contenu(_ modele: ModeleGymbro) -> some View {
        @Bindable var m = modele
        VStack(spacing: 0) {
            let recues = modele.demandesRecues.count
            Pastilles(choix: ModeleGymbro.Onglet.allCases.map { ($0, $0.libelle) }, selection: $m.onglet, libelle: "Gymbro",
                      attente: recues > 0 ? [.amis: (nombre: recues, dit: "\(recues) demande\(recues > 1 ? "s" : "") à accepter")] : [:])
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
                                Text("@\(inv.pseudo) t'invite à sa séance").font(.system(size: 14.5, weight: .semibold)).foregroundStyle(Theme.encre)
                                Text(inv.programme?.nom ?? "Séance libre").font(.caption).foregroundStyle(Theme.gris)
                            }
                            Spacer()
                            PastilleRejoindre()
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
                        Image(systemName: "hands.clap.fill").font(.title3).foregroundStyle(Theme.accent).accessibilityHidden(true)
                        Text("**\(modele.respectsRecus.count) respect\(modele.respectsRecus.count > 1 ? "s" : "")** reçu\(modele.respectsRecus.count > 1 ? "s" : "") de \(qui)")
                            .font(.subheadline)
                    }
                }
            }
            if modele.fil == nil {
                Section { Text(modele.charge ? "Le fil de tes gymbros n'est pas disponible pour l'instant." : "Chargement…").font(.callout).foregroundStyle(Theme.gris) }
            } else if modele.fil!.isEmpty {
                Section {
                    VStack(spacing: 8) {
                        Text(modele.amis.isEmpty ? "Ton fil est vide" : "Rien de neuf pour l'instant").font(.headline)
                        Text(modele.amis.isEmpty ? "Ajoute des gymbros pour voir leurs séances ici et les encourager." : "Aucune séance partagée par tes gymbros ces 14 derniers jours.")
                            .font(.callout).foregroundStyle(Theme.gris).multilineTextAlignment(.center)
                        Button(modele.amis.isEmpty ? "Ajouter un gymbro" : "Mes gymbros") { modele.onglet = .amis }.buttonStyle(.petit)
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
                                Text("@" + s.pseudo).font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.encre)
                                Text("\(modele.date(s)) · \(r.titre)").font(.system(size: 12.5)).foregroundStyle(Theme.gris)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    if record != nil { MotAvecSymbole(symbole: "trophy.fill", mot: "Record").font(.system(size: 12, weight: .heavy)).foregroundStyle(Theme.oliveTexte) }
                    Menu {
                        Button("Signaler", systemImage: "flag") { signalement = s.pseudo }
                        Button("Bloquer", systemImage: "hand.raised", role: .destructive) { blocage = s.pseudo }
                    } label: { Image(systemName: "ellipsis").foregroundStyle(Theme.gris).frame(width: 32, height: 32) }
                }
                HStack(spacing: 18) {
                    if r.duree > 0 { stat("\(r.duree)", "min") }
                    stat("\(r.series)", r.series > 1 ? "séries" : "série")
                    if r.volume > 0 { stat(JSONValeur.nombreFr(Double(r.volume), decimales: 0), "kg") }
                    Spacer()
                }
                if !r.muscles.isEmpty { Text(r.muscles.joined(separator: " · ")).font(.system(size: 12.5)).foregroundStyle(Theme.gris) }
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
                            .background(Capsule().fill(s.monRespect ? Theme.accent : Theme.creux))
                            .foregroundStyle(s.monRespect ? Theme.surAccent : Theme.accentSurSable)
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
            Text(u).font(.system(size: 12.5)).foregroundStyle(Theme.gris)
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
                            .font(.callout).foregroundStyle(Theme.gris).multilineTextAlignment(.center)
                        if modele.amis.isEmpty { Button("Inviter un ami") { modele.onglet = .amis }.buttonStyle(.petit) }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
            } else {
                Section {
                    ForEach(Array(liste.enumerated()), id: \.element.id) { i, p in
                        let (v, u) = Gymbro.valeurClassement(p.v, mesure: modele.mesure.rawValue)
                        HStack(spacing: 12) {
                            Text("\(i + 1)").font(.system(size: 16, weight: .heavy, design: .rounded)).frame(width: 26).foregroundStyle(i == 0 ? Theme.oliveTexte : Theme.gris)
                            BulleGymbro(pseudo: p.pseudo, taille: 38, avatar: p.moi ? nil : modele.profils[p.pseudo.lowercased()]?.avatar, cadre: p.cadre)
                            Text(p.moi ? "Toi" : "@" + p.pseudo).font(.system(size: 16, weight: p.moi ? .heavy : .semibold))
                            Spacer()
                            Text("\(v) \(u)").font(.system(size: 15, weight: .bold)).monospacedDigit()
                        }
                        .listRowBackground(p.moi ? Pastel.sable.fond : Theme.carte)
                        .accessibilityElement(children: .combine)
                    }
                } footer: {
                    if let defi = Gymbro.defi(liste, mesure: modele.mesure.rawValue) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(texteEnGras(defi)).font(.callout).foregroundStyle(Theme.encre)
                            Text(modele.periodeClassement).font(.footnote).foregroundStyle(Theme.gris)
                        }
                        .padding(.top, 6)
                    }
                }
            }
        }
        .refreshable { await modele.charger(force: true) }
    }

    // MARK: Mes gymbros

    /// Répondre à une demande.
    private func reponses(_ modele: ModeleGymbro, _ pseudo: String) -> some View {
        HStack(spacing: 10) {
            Button("Accepter") { Task { await modele.repondre(pseudo, accepter: true) } }.buttonStyle(.petit)
            Button("Refuser") { Task { await modele.repondre(pseudo, accepter: false) } }.buttonStyle(.bordered).controlSize(.small).fixedSize()
        }
    }

    private func amis(_ modele: ModeleGymbro) -> some View {
        List {
            Section {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.gris)
                    TextField("Chercher un nom d'utilisateur", text: Binding(get: { modele.recherche }, set: { modele.taper($0) }))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($chercheUnNom)
                }
                ForEach(modele.resultats, id: \.self) { pseudo in
                    HStack(spacing: 12) {
                        BulleGymbro(pseudo: pseudo, taille: 38, avatar: modele.profils[pseudo.lowercased()]?.avatar)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("@" + pseudo).font(.system(size: 16, weight: .semibold))
                            Text(modele.etatRecherche(pseudo)).font(.system(size: 12.5)).foregroundStyle(Theme.gris)
                        }
                        Spacer()
                        let l = modele.lien(pseudo)
                        if l == nil { Button("Ajouter") { Task { await modele.demander(pseudo) } }.buttonStyle(.petit) }
                        else if let l, l.recue && !l.acceptee { Button("Accepter") { Task { await modele.repondre(pseudo, accepter: true) } }.buttonStyle(.petit) }
                    }
                }
            } header: { Text("Ajouter un gymbro") }
            if !modele.demandesRecues.isEmpty {
                Section {
                    ForEach(modele.demandesRecues) { l in
                        let nom = Text("@" + l.pseudo).font(.system(size: 16, weight: .semibold)).lineLimit(1)
                        // Un nom long prend sa ligne, les boutons passent dessous.
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 12) {
                                BulleGymbro(pseudo: l.pseudo, taille: 38)
                                nom.fixedSize()
                                Spacer(minLength: 0)
                                reponses(modele, l.pseudo)
                            }
                            HStack(alignment: .top, spacing: 12) {
                                BulleGymbro(pseudo: l.pseudo, taille: 38)
                                VStack(alignment: .leading, spacing: 8) {
                                    nom.minimumScaleFactor(0.7)
                                    reponses(modele, l.pseudo)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                } header: { Text("Demandes reçues") }
            }
            Section {
                if modele.amis.isEmpty { Text("Aucun gymbro pour l'instant.").font(.callout).foregroundStyle(Theme.gris) }
                ForEach(modele.amis) { l in
                    let p = modele.profils[l.pseudo.lowercased()]
                    HStack(spacing: 12) {
                        Button { ficheOuverte = l.pseudo } label: {
                            HStack(spacing: 12) {
                                BulleGymbro(pseudo: l.pseudo, taille: 42, avatar: p?.avatar)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("@" + l.pseudo).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.encre)
                                    if let bio = p?.bio, !bio.isEmpty { Text(bio).font(.system(size: 12.5)).foregroundStyle(Theme.gris).lineLimit(2).multilineTextAlignment(.leading) }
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
                        } label: { Image(systemName: "ellipsis").foregroundStyle(Theme.gris).frame(width: 36, height: 36).contentShape(Rectangle()) }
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
