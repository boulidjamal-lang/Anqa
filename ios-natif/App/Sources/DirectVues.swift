import SwiftUI
import AskesisCoeur

/// Une série faite d'un gymbro, en pastille (`chipDirectHTML`).
struct PastilleSerie: View {
    let serie: SerieDirecte
    let exo: Exercice?

    var body: some View {
        HStack(spacing: 4) {
            // Le trophée est dessiné à côté (le texte de l'appli web finit par un emoji).
            Text(Direct.texteSerie(serie, exo: exo).replacingOccurrences(of: " 🏆", with: ""))
            if serie.record { Image(systemName: "trophy.fill").imageScale(.small).foregroundStyle(Theme.oliveTexte).accessibilityLabel("record") }
        }
            .font(.system(size: 12.5, weight: .semibold)).monospacedDigit()
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background(Capsule().fill(serie.record ? Theme.olive.opacity(0.28) : Theme.creux))
    }
}

/// Le point olive « en direct ».
struct PointDirect: View {
    var body: some View {
        Circle().fill(Theme.olive).frame(width: 8, height: 8)
            .overlay(Circle().stroke(Theme.olive.opacity(0.35), lineWidth: 4))
            .accessibilityHidden(true)
    }
}

struct PastilleEnDirect: View {
    var body: some View {
        HStack(spacing: 6) { PointDirect(); Text("En direct").font(.system(size: 12, weight: .heavy)) }
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(Capsule().fill(Theme.olive.opacity(0.18)))
            .foregroundStyle(Theme.oliveTexte)
    }
}

/// « Encourager » : un mot à un gymbro en séance, grisé une minute (`boutonEncouragerHTML`).
struct BoutonEncourager: View {
    @Environment(Application.self) private var application
    let pseudo: String
    var grand = false

    var body: some View {
        let envoye = application.encourage(pseudo)
        Button {
            Task { await application.encourager(pseudo) }
        } label: {
            MotAvecSymbole(symbole: envoye ? "checkmark" : "hands.clap.fill", mot: envoye ? "Envoyé" : "Encourager" + (grand ? " @" + pseudo : ""))
                .font(.system(size: 14, weight: .semibold))
                .frame(maxWidth: grand ? .infinity : nil)
                .padding(.horizontal, 14).padding(.vertical, grand ? 11 : 7)
                .background(Capsule().fill(envoye ? Theme.gris.opacity(0.15) : Theme.accent.opacity(0.13)))
                .foregroundStyle(envoye ? Theme.gris : Theme.accent)
                .toucherLarge(8, cotes: 3)
        }
        .buttonStyle(.plain)
        .disabled(envoye)
        .accessibilityAddTraits(envoye ? .isSelected : [])
    }
}

/// La séance d'un gymbro en ce moment, dans le fil (`carteDirectHTML`).
struct CarteDirect: View {
    @Environment(Application.self) private var application
    let ami: DirectAmi
    let avatar: String?
    let suivre: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let t = application.maintenant.timeIntervalSince1970 * 1000
            let r = Direct.resume(ami, maintenant: t), repos = Direct.reposEcoule(ami, maintenant: t)
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    BulleGymbro(pseudo: ami.pseudo, taille: 40, avatar: avatar, cadre: "or")
                    VStack(alignment: .leading, spacing: 1) {
                        Text("@" + ami.pseudo).font(.system(size: 16, weight: .bold))
                        Text(ami.nom + (r.minutes.map { " · depuis \($0) min" } ?? "")).font(.system(size: 12.5)).foregroundStyle(Theme.gris)
                    }
                    Spacer()
                    PastilleEnDirect()
                }
                if !ami.ex.isEmpty {
                    HStack(spacing: 3) {
                        ForEach(Array(ami.ex.enumerated()), id: \.offset) { i, e in
                            let part: Double = i < r.courant || r.courant < 0 ? 1 : i == r.courant ? Double(e.faites) / Double(max(1, e.n)) : 0
                            Capsule().fill(Theme.creux).frame(height: 5)
                                .overlay(alignment: .leading) { GeometryReader { g in Capsule().fill(i == r.courant ? Theme.encre : Theme.olive).frame(width: g.size.width * part) } }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    if ami.ex.isEmpty {
                        Text("Séance libre").font(.caption).foregroundStyle(Theme.gris)
                        Text("Pas encore d’exercice").font(.system(size: 15, weight: .semibold))
                    } else if r.courant >= 0 {
                        let x = ami.ex[r.courant]
                        Text("Exercice \(r.courant + 1) sur \(ami.ex.count)").font(.caption).foregroundStyle(Theme.gris)
                        Text(application.entrainement?.carnet.trouver(.texte(x.id))?.nom ?? x.nom).font(.system(size: 15, weight: .semibold))
                        Text("Série \(min(x.faites + 1, x.n)) sur \(x.n)" + (repos.map { " · au repos depuis " + Direct.dureeMinSec($0) } ?? "")).font(.caption).foregroundStyle(Theme.gris)
                    } else {
                        Text("Dernière ligne droite").font(.caption).foregroundStyle(Theme.gris)
                        Text("Tous ses exercices sont faits").font(.system(size: 15, weight: .semibold))
                    }
                }
                HStack(spacing: 18) {
                    stat("\(r.series)", r.series > 1 ? "séries" : "série")
                    stat(JSONValeur.nombreFr(Double(r.volume), decimales: 0), "kg")
                    if r.records > 0 { stat("\(r.records)", r.records > 1 ? "records" : "record") }
                    else if let m = r.minutes { stat("\(m)", "min") }
                    Spacer()
                }
                HStack {
                    BoutonEncourager(pseudo: ami.pseudo)
                    // De la même taille qu'« Encourager », et qui se touche sans viser.
                    Button(action: suivre) {
                        Text("Suivre sa séance")
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Theme.creux, in: Capsule())
                            .foregroundStyle(Theme.encre)
                            .toucherLarge(8, cotes: 3)
                    }
                    .buttonStyle(.plain)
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
}

/// La séance d'un gymbro, suivie en direct : ses exercices, ses séries, son repos (`renderDirectVue`).
struct DirectVue: View {
    @Environment(Application.self) private var application
    let modele: ModeleGymbro
    let pseudo: String

    var body: some View {
        let ami = application.directDe(pseudo)
        // L'horloge autour de la liste : dedans, elle en faisait une seule ligne, aux exercices décalés.
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            List {
                if let ami, !ami.fini {
                    contenu(ami)
                } else {
                    Section {
                        VStack(spacing: 8) {
                            Text(ami != nil ? "Séance terminée" : "Plus en séance").font(.headline)
                            Text(ami != nil ? "Elle arrive dans le fil dans un instant." : "@\(pseudo) n'a pas de séance en cours.").font(.callout).foregroundStyle(Theme.gris)
                        }.frame(maxWidth: .infinity).padding(.vertical, 8)
                    }
                }
            }
            .listSectionSpacing(14)
        }
        .navigationTitle("@" + pseudo)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { if let ami, !ami.fini { PastilleEnDirect() } } }
        // Des nouvelles rapides : l'écran Gymbro, dessous, les demande déjà et les arrête en se fermant.
        .onAppear { application.directRapide = true; Task { await application.chargerDirect(force: true) } }
        .refreshable { await application.chargerDirect(force: true) }
    }

    @ViewBuilder
    private func contenu(_ d: DirectAmi) -> some View {
        let t = application.maintenant.timeIntervalSince1970 * 1000
        let r = Direct.resume(d, maintenant: t), repos = Direct.reposEcoule(d, maintenant: t)
        Section {
            HStack(spacing: 12) {
                BulleGymbro(pseudo: d.pseudo, taille: 52, avatar: modele.profils[pseudo.lowercased()]?.avatar, cadre: "or")
                VStack(alignment: .leading, spacing: 2) {
                    Text(d.nom).font(.system(size: 17, weight: .bold))
                    Text((r.minutes.map { "Depuis \($0) min · " } ?? "") + "\(r.series) série\(r.series > 1 ? "s" : "") · \(JSONValeur.nombreFr(Double(r.volume), decimales: 0)) kg")
                        .font(.caption).foregroundStyle(Theme.gris)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        Section {
            if d.ex.isEmpty { Text("Pas encore d’exercice.").font(.callout).foregroundStyle(Theme.gris) }
            ForEach(Array(d.ex.enumerated()), id: \.offset) { i, e in
                let faites = e.s.compactMap { $0 }
                let etat = r.courant < 0 || (i < r.courant && faites.count >= e.n) ? 0 : i == r.courant ? 1 : faites.isEmpty ? 2 : 0
                let exo = application.entrainement?.carnet.trouver(.texte(e.id))
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        Circle().fill(etat < 2 ? Theme.olive.opacity(0.2) : Theme.creux).frame(width: 26, height: 26)
                        if etat == 0 { Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(Theme.oliveTexte) }
                        else if etat == 1 { PointDirect() }
                        else { Text("\(i + 1)").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.gris) }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(exo?.nom ?? e.nom).font(.system(size: 15, weight: .semibold))
                        if etat == 2 {
                            Text("\(e.n) série\(e.n > 1 ? "s" : "") · à venir").font(.caption).foregroundStyle(Theme.gris)
                        } else {
                            FlowPastilles {
                                ForEach(Array(faites.enumerated()), id: \.offset) { _, x in PastilleSerie(serie: x, exo: exo) }
                                if etat == 1 { Text("série \(min(faites.count + 1, e.n))…").font(.system(size: 12.5)).foregroundStyle(Theme.gris).padding(.horizontal, 9).padding(.vertical, 4).overlay(Capsule().strokeBorder(Theme.gris.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [3]))) }
                            }
                            if etat == 1, let repos { Text("Au repos depuis \(Direct.dureeMinSec(repos))").font(.caption).foregroundStyle(Theme.gris) }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
        Section {
            BoutonEncourager(pseudo: d.pseudo, grand: true)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        } footer: {
            let il = Int(max(0, ((t - d.maj) / 1000).rounded()))
            Text("Mis à jour " + (il < 60 ? "il y a \(il) s" : Direct.ilYA(d.maj, maintenant: t))).monospacedDigit().frame(maxWidth: .infinity)
        }
    }
}

/// Des pastilles qui passent à la ligne.
struct FlowPastilles<Contenu: View>: View {
    @ViewBuilder let contenu: Contenu
    var body: some View {
        FlowLayoutPastilles(espace: 6) { contenu }
    }
}

private struct FlowLayoutPastilles: Layout {
    let espace: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let largeur = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, ligne: CGFloat = 0, maxX: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > largeur, x > 0 { x = 0; y += ligne + espace; ligne = 0 }
            x += s.width + espace; ligne = max(ligne, s.height); maxX = max(maxX, x - espace)
        }
        return CGSize(width: proposal.width ?? maxX, height: y + ligne)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, ligne: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += ligne + espace; ligne = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + espace; ligne = max(ligne, s.height)
        }
    }
}

// MARK: Séance à deux

/// En séance : inviter un gymbro, ou l'état du duo (`renderDuoSession`).
struct ZoneDuo: View {
    @Environment(Application.self) private var application
    /// Choisir le gymbro à inviter : l'écran de la séance ouvre la fenêtre.
    let inviter: () -> Void
    @State private var quitter = false

    var body: some View {
        let amis = application.gymbroAmis
        let duo = application.duoEnCours
        Group {
            if !application.directActif || (duo == nil && amis == 0) {
                EmptyView()
            } else if let d = duo {
                bandeau(d)
            } else {
                Button(action: inviter) {
                    HStack(spacing: 12) {
                        Image(systemName: "person.badge.plus").font(.system(size: 20)).foregroundStyle(Theme.accent)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("S'entraîner avec un gymbro").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.encre)
                            Text("La même séance, chacun ses charges").font(.caption).foregroundStyle(Theme.gris)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .padding(14)
                    .carteOlive(18)
                }
                .buttonStyle(.plain)
            }
        }
        .confirmationDialog("Quitter la séance à deux avec @\(application.duoEnCours?.pseudo ?? "") ?", isPresented: $quitter, titleVisibility: .visible) {
            Button("Quitter", role: .destructive) { application.quitterDuo() }
            Button("Annuler", role: .cancel) {}
        } message: { Text("Tu continues ta séance seul.") }
        .onAppear { if duo != nil { application.directRapide = true } }
        .onChange(of: application.duoEnCours?.id) { _, id in application.directRapide = id != nil }
        .onDisappear { application.directRapide = false }
    }

    @ViewBuilder
    private func bandeau(_ d: DuoEnCours) -> some View {
        let p = application.directDe(d.pseudo)
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                BulleGymbro(pseudo: d.pseudo, taille: 40, cadre: d.statut == .acceptee && p?.fini == false ? "or" : nil)
                VStack(alignment: .leading, spacing: 1) {
                    switch d.statut {
                    case .attente:
                        Text("Invitation envoyée à @\(d.pseudo)").font(.system(size: 15, weight: .semibold))
                        Text("Visible en ouvrant l'appli").font(.caption).foregroundStyle(Theme.gris)
                    case .acceptee:
                        Text("Avec @\(d.pseudo)").font(.system(size: 15, weight: .semibold))
                        Text(p == nil ? "Ouvre sa séance…" : p!.fini ? "A terminé sa séance ✓" : "En direct · séries partagées").font(.caption).foregroundStyle(p?.fini == false ? Theme.oliveTexte : Theme.gris)
                    case .refusee, .terminee:
                        Text(d.statut == .refusee ? "@\(d.pseudo) ne peut pas maintenant" : "@\(d.pseudo) a quitté la séance à deux").font(.system(size: 15, weight: .semibold))
                        Text(d.statut == .refusee ? "Invite quelqu'un d'autre, ou continue de ton côté" : "Tu continues de ton côté").font(.caption).foregroundStyle(Theme.gris)
                    }
                }
                Spacer()
                switch d.statut {
                case .attente: Button("Annuler") { application.annulerDuo() }.buttonStyle(.bordered).controlSize(.small)
                case .acceptee: Button { quitter = true } label: { Image(systemName: "ellipsis").frame(width: 32, height: 32) }.accessibilityLabel("Options de la séance à deux")
                default: Button("OK") { application.oublierDuo() }.buttonStyle(.bordered).controlSize(.small)
                }
            }
            let manquants = d.statut == .acceptee ? application.exercicesManquantsDuo() : []
            if !manquants.isEmpty {
                Button {
                    application.ajouterExercicesDuo()
                } label: {
                    Text("+ Ajouter \(manquants.count > 1 ? "ses \(manquants.count) exercices" : "son exercice") : " + manquants.map(\.nom).joined(separator: ", "))
                        .font(.system(size: 13.5, weight: .semibold)).multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10).background(RoundedRectangle(cornerRadius: 12).fill(Theme.accent.opacity(0.13))).foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .carteOlive(18)
        .overlay { if d.statut == .acceptee { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Theme.olive.opacity(0.6), lineWidth: 1.5) } }
    }
}

/// Sous un de mes exercices : ses séries à lui, quand on s'entraîne à deux (`duoLigneHTML`).
struct LigneDuo: View {
    @Environment(Application.self) private var application
    let exerciceId: String?

    var body: some View {
        if let d = application.duoAccepte, let p = application.directDe(d.pseudo), let id = exerciceId, let e = p.ex.first(where: { $0.id == id }) {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                let t = application.maintenant.timeIntervalSince1970 * 1000
                let r = Direct.resume(p, maintenant: t), repos = Direct.reposEcoule(p, maintenant: t)
                let courant = r.courant >= 0 && p.ex[r.courant] == e
                let etat = p.fini ? "A terminé" : e.faites >= e.n ? "Fini ✓" : courant ? (repos.map { "Repos " + Direct.dureeMinSec($0) } ?? "En cours") : ""
                let exo = application.entrainement?.carnet.trouver(.texte(id))
                HStack(alignment: .top, spacing: 8) {
                    BulleGymbro(pseudo: d.pseudo, taille: 26, cadre: p.fini ? nil : "or")
                    VStack(alignment: .leading, spacing: 4) {
                        Text("@" + d.pseudo).font(.caption2.weight(.semibold)).foregroundStyle(Theme.gris)
                        if e.faites > 0 {
                            FlowPastilles { ForEach(Array(e.s.compactMap { $0 }.enumerated()), id: \.offset) { _, x in PastilleSerie(serie: x, exo: exo) } }
                        } else {
                            Text("pas encore commencé").font(.caption).foregroundStyle(Theme.gris)
                        }
                    }
                    Spacer(minLength: 4)
                    if !etat.isEmpty { Text(etat).font(.caption.weight(.semibold)).foregroundStyle(Theme.gris).monospacedDigit() }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.creux))
            }
        }
    }
}

/// Choisir le gymbro à inviter à ma séance (`renderInviterDuo`).
struct FeuilleInviterDuo: View {
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @State private var modele: ModeleGymbro?
    @State private var message: String?

    var body: some View {
        NavigationStack {
            List {
                if let s = application.entrainement?.seance {
                    Section {
                        Text(s.champs["programmeId"]?.estVraiJS == true
                             ? "Ton gymbro reçoit ta séance **\(s.nom)** : mêmes exercices, dans le même ordre, avec **ses** charges. Vous voyez les séries de l'autre en direct, et chacun garde la séance dans son historique."
                             : "Ton gymbro rejoint ta séance libre avec **ses** charges, reçoit les exercices déjà ajoutés, et ceux que vous ajoutez ensuite se rajoutent d'un geste chez l'autre. Vous voyez les séries de l'autre en direct.")
                            .font(.callout).foregroundStyle(Theme.gris)
                    }
                }
                Section {
                    if let modele {
                        if modele.amis.isEmpty { Text("Ajoute des gymbros pour vous entraîner ensemble.").foregroundStyle(Theme.gris) }
                        ForEach(modele.amis) { l in
                            let live = application.directVisibleDe(l.pseudo)
                            let invite = application.duoEnCours?.pseudo.lowercased() == l.pseudo.lowercased()
                            HStack(spacing: 12) {
                                BulleGymbro(pseudo: l.pseudo, taille: 44, avatar: modele.profils[l.pseudo.lowercased()]?.avatar, cadre: live != nil ? "or" : nil)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("@" + l.pseudo).font(.system(size: 16, weight: .semibold))
                                    Text(invite ? "Visible en ouvrant l'appli" : live != nil ? "En séance en ce moment" : "").font(.caption).foregroundStyle(Theme.gris)
                                }
                                Spacer()
                                Button(invite ? "Invité ✓" : "Inviter") {
                                    Task {
                                        if let m = await application.inviterDuo(l.pseudo) { message = m } else { try? await Task.sleep(for: .milliseconds(600)); fermer() }
                                    }
                                }
                                .buttonStyle(.petit).disabled(invite)
                            }
                        }
                    } else { ProgressView() }
                } header: { Text("Inviter un gymbro") }
            }
            .navigationTitle("Séance à deux")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fermer") { fermer() } } }
            .alert("Séance à deux", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(message ?? "") }
        }
        .task {
            if modele == nil { modele = ModeleGymbro(application: application) }
            await modele?.charger()
            await application.chargerDirect(force: true)
        }
        .presentationDetents([.medium, .large])
    }
}

/// « Rejoindre », dans une ligne qui se touche en entier : le petit bouton corail, dessiné seulement.
struct PastilleRejoindre: View {
    var body: some View {
        Text("Rejoindre")
            .font(.system(size: 14, weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .fixedSize()
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Theme.corail, in: Capsule())
            .background(Capsule().fill(Theme.corailOmbre).offset(y: 3))
            .padding(.bottom, 3)
    }
}

/// « @lea t'invite à sa séance » : la carte d'invitation, en tête de l'écran (`majBandeauInvitation`).
struct BandeauInvitationDuo: View {
    @Environment(Application.self) private var application
    let ouvrir: (DuoGymbro) -> Void

    var body: some View {
        if let inv = application.invitationDuo() {
            let t = application.maintenant.timeIntervalSince1970 * 1000
            let n = application.exercicesDuoActuels(inv).count
            Button { ouvrir(inv) } label: {
                HStack(spacing: 10) {
                    BulleGymbro(pseudo: inv.pseudo, taille: 36)
                    // Deux lignes, pas plus : le bandeau est posé sur l'écran, il en cache le moins possible.
                    VStack(alignment: .leading, spacing: 1) {
                        ViewThatFits(in: .horizontal) {
                            Text("@\(inv.pseudo) t'invite à sa séance")
                            Text("@\(inv.pseudo) t'invite")
                        }
                        .font(.system(size: 14.5, weight: .semibold)).foregroundStyle(Theme.encre).lineLimit(1)
                        Text((inv.programme?.nom ?? "Séance libre") + (n > 0 ? " · \(n) exercice\(n > 1 ? "s" : "")" : "") + " · " + Direct.ilYA(inv.creeLe, maintenant: t))
                            .font(.system(size: 12)).foregroundStyle(Theme.gris).lineLimit(1).minimumScaleFactor(0.85)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    PastilleRejoindre()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
                .padding(.horizontal, 12)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("@\(inv.pseudo) t'invite à sa séance \(inv.programme?.nom ?? "") : voir l'invitation")
        }
    }
}

/// L'invitation en détail : les exercices, avec la dernière fois de chacun ; « Rejoindre » ou « Pas maintenant » (`ouvrirInvitationDuo`).
struct FeuilleInvitationDuo: View {
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    let invitation: DuoGymbro
    let rejoint: () -> Void
    @State private var occupe = false
    @State private var message: String?
    @State private var remplacement: (ProgrammeDuo, DuoGymbro)?

    var body: some View {
        let live = application.directVisibleDe(invitation.pseudo)
        let exs = application.exercicesDuoActuels(invitation)
        let t = application.maintenant.timeIntervalSince1970 * 1000
        let carnet = application.entrainement?.carnet
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        BulleGymbro(pseudo: invitation.pseudo, taille: 44, cadre: live != nil ? "or" : nil)
                        VStack(alignment: .leading, spacing: 2) {
                            Text((invitation.programme?.nom ?? "Séance libre") + (exs.isEmpty ? "" : " · \(exs.count) exercice\(exs.count > 1 ? "s" : "")")).font(.system(size: 16, weight: .bold))
                            Text((invitation.programme?.debut.map { "Commencée " + Direct.ilYA($0, maintenant: t) } ?? "Invitation " + Direct.ilYA(invitation.creeLe, maintenant: t))
                                 + (live.map { l in " · \(Direct.resume(l, maintenant: t).series) série(s) faite(s)" } ?? "")).font(.caption).foregroundStyle(Theme.gris)
                        }
                    }
                }
                Section {
                    if exs.isEmpty {
                        Text("Pas encore d'exercice : tu démarres une séance libre. Quand @\(invitation.pseudo) en ajoute un, tu l'ajoutes d'un geste (avec tes charges) et vous voyez vos séries.").font(.callout).foregroundStyle(Theme.gris)
                    }
                    ForEach(Array(exs.enumerated()), id: \.offset) { _, e in
                        let exo = carnet?.trouver(.texte(e.id))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(exo?.nom ?? e.nom).font(.system(size: 15, weight: .semibold))
                            Text("\(e.n) série\(e.n > 1 ? "s" : "")" + (exo == nil ? " · pas dans ta bibliothèque" : "")).font(.caption).foregroundStyle(Theme.gris)
                        }
                    }
                } footer: { if !exs.isEmpty { Text("Ta séance démarre avec ces exercices et **tes** charges habituelles. Tu peux en retirer ou en ajouter.") } }
                Section {
                    Button { Task { await repondre(true) } } label: {
                        HStack { Spacer(); if occupe { ProgressView().padding(.trailing, 6) }; Text(occupe ? "Connexion à la séance…" : "Rejoindre").fontWeight(.bold); Spacer() }
                    }
                    .disabled(occupe)
                    Button("Pas maintenant", role: .cancel) { Task { await repondre(false) } }.disabled(occupe)
                }
            }
            .navigationTitle("Séance de @" + invitation.pseudo)
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Tu as déjà une séance en cours (\(application.entrainement?.seance?.nom ?? "séance libre")). La remplacer par celle de @\(invitation.pseudo) ? La tienne ne sera pas enregistrée.", isPresented: Binding(get: { remplacement != nil }, set: { if !$0 { remplacement = nil } }), titleVisibility: .visible) {
                Button("Remplacer", role: .destructive) { if let (p, i) = remplacement { application.rejoindreDuo(i, programme: p, remplacer: true); remplacement = nil; fermer(); rejoint() } }
                Button("Garder la mienne") { if let (p, i) = remplacement { application.rejoindreDuo(i, programme: p, remplacer: false); remplacement = nil; fermer(); rejoint() } }
                Button("Annuler", role: .cancel) { remplacement = nil }
            } message: { Text("Si tu gardes la tienne, vous verrez quand même vos séries.") }
            .alert("Séance à deux", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(message ?? "") }
        }
        .presentationDetents([.medium, .large])
    }

    private func repondre(_ accepter: Bool) async {
        occupe = accepter
        defer { occupe = false }
        switch await application.repondreInvitationDuo(invitation, accepter: accepter) {
        case .refusee: fermer()
        case .erreur(let m): message = m
        case .acceptee(let programme, let inv):
            if application.entrainement?.seance != nil { remplacement = (programme, inv) }
            else { application.rejoindreDuo(inv, programme: programme, remplacer: true); fermer(); rejoint() }
        }
    }
}

/// Un bandeau posé en haut de l'écran quelques secondes : un record, le mot d'un gymbro.
struct BandeauDuHaut: View {
    let symbole: String
    let titre: String
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbole).font(.title3).foregroundStyle(Theme.oliveTexte)
            VStack(alignment: .leading, spacing: 1) {
                Text(titre).font(.subheadline.weight(.bold)).foregroundStyle(Theme.encre)
                if !detail.isEmpty { Text(detail).font(.footnote).foregroundStyle(Theme.gris).lineLimit(2) }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .carteOlive(18)
        .shadow(color: Color.black.opacity(0.18), radius: 14, y: 6)
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .transition(.move(edge: .top).combined(with: .opacity))
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// Les mots des gymbros (« @lea t'encourage », « @tom te rejoint », son record), en bandeau par-dessus cet écran. `racine` : sous
    /// une feuille, il ne se verrait pas ; il attend qu'elle se referme (un écran posé dessus a pu le montrer entre-temps).
    func annoncesDesGymbros(racine: Bool = false) -> some View { modifier(AnnoncesDesGymbros(racine: racine)) }
}

private struct AnnoncesDesGymbros: ViewModifier {
    let racine: Bool
    @Environment(Application.self) private var application
    @State private var montree: AnnonceDirect?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let a = montree {
                    BandeauDuHaut(symbole: a.symbole, titre: a.titre, detail: a.sous)
                        .onTapGesture { application.annonceDirect = nil }
                        .accessibilityHint("Touche pour le cacher")
                }
            }
            .animation(.snappy, value: montree)
            .sensoryFeedback(.success, trigger: montree) { _, a in a != nil }
            .task(id: application.annonceDirect) {
                guard let a = application.annonceDirect else { montree = nil; return }
                if racine { while !Task.isCancelled && uneFeuilleEstOuverte() { try? await Task.sleep(for: .milliseconds(500)) } }
                guard !Task.isCancelled else { return }
                montree = a
                AccessibilityNotification.Announcement("\(a.titre). \(a.sous)").post()
                try? await Task.sleep(for: .seconds(5))
                if !Task.isCancelled && application.annonceDirect == a { application.annonceDirect = nil }
            }
    }
}
