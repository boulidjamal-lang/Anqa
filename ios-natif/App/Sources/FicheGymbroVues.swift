import SwiftUI
import AskesisCoeur

/// La fiche d'un gymbro face à moi : qui mène cette semaine, la régularité sur 8 semaines, ses records, ce qu'il travaille, le duel sur
/// vos exercices communs et ses dernières séances (`comparerGymbro`).
struct FicheGymbroVue: View {
    let modele: ModeleGymbro
    let pseudo: String
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @State private var toutLeDuel = false
    @State private var signalement = false
    @State private var blocage = false
    @State private var retrait = false

    var body: some View {
        let f = modele.fiche(pseudo)
        List {
            if let live = application.directVisibleDe(pseudo) {
                let t = application.maintenant.timeIntervalSince1970 * 1000
                Section {
                    NavigationLink {
                        DirectVue(modele: modele, pseudo: pseudo)
                    } label: {
                        HStack(spacing: 8) {
                            PointDirect()
                            (Text("En séance").bold() + Text(" · " + live.nom + (Direct.resume(live, maintenant: t).minutes.map { " · depuis \($0) min" } ?? ""))).font(.subheadline)
                            Spacer()
                            Text("Suivre").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                        }
                    }
                }
            }
            if let f {
                entete(f)
                if f.lignes.isEmpty {
                    Section { Text("@\(pseudo) n'a aucune séance partagée sur les 90 derniers jours (ou a désactivé le partage).").font(.callout).foregroundStyle(Theme.gris) }
                } else {
                    semaine(f)
                    regularite(f)
                    if !f.records.isEmpty { records(f) }
                    if !f.muscles.isEmpty { muscles(f) }
                    if !f.duels.isEmpty { duels(f) }
                    seances(f)
                }
            } else {
                Section {
                    if modele.ficheIndisponible(pseudo) {
                        Text("Les séances de @\(pseudo) ne sont pas disponibles pour l'instant.").font(.callout).foregroundStyle(Theme.gris)
                    } else {
                        ProgressView().frame(maxWidth: .infinity)
                    }
                }
            }
            Section {
                Button("Retirer de mes gymbros") { retrait = true }.foregroundStyle(Theme.alerte)
                Button("Signaler") { signalement = true }
                Button("Bloquer", role: .destructive) { blocage = true }
            }
        }
        .navigationTitle("@" + pseudo)
        .navigationBarTitleDisplayMode(.inline)
        .task { await modele.chargerFiche(pseudo) }
        .refreshable { await modele.chargerFiche(pseudo, force: true) }
        .confirmationDialog("Signaler ce compte ?", isPresented: $signalement, titleVisibility: .visible) {
            ForEach(["Contenu inapproprié", "Harcèlement", "Faux compte ou spam", "Autre"], id: \.self) { motif in
                Button(motif) { Task { await modele.signaler(pseudo, motif: motif) } }
            }
            Button("Annuler", role: .cancel) {}
        } message: { Text("@\(pseudo)") }
        .confirmationDialog("Bloquer @\(pseudo) ?", isPresented: $blocage, titleVisibility: .visible) {
            Button("Bloquer", role: .destructive) { Task { await modele.bloquer(pseudo); fermer() } }
            Button("Annuler", role: .cancel) {}
        } message: { Text("Vous ne serez plus gymbros, vous ne verrez plus vos séances, et aucune nouvelle demande ne sera possible entre vous.") }
        .confirmationDialog("Retirer @\(pseudo) de tes gymbros ?", isPresented: $retrait, titleVisibility: .visible) {
            Button("Retirer", role: .destructive) { Task { await modele.retirer(pseudo); fermer() } }
            Button("Annuler", role: .cancel) {}
        } message: { Text("Vous ne verrez plus vos séances l'un de l'autre.") }
    }

    private func gras(_ html: String) -> AttributedString {
        ConstatCoach(cle: "", prio: 0, icone: "", texte: html, action: nil).segments.reduce(into: AttributedString()) { r, s in
            var a = AttributedString(s.texte)
            if s.gras { a.inlinePresentationIntent = .stronglyEmphasized }
            r.append(a)
        }
    }

    private func entete(_ f: FaceAFace) -> some View {
        Section {
            VStack(spacing: 12) {
                HStack(spacing: 18) {
                    VStack(spacing: 6) {
                        BulleGymbro(pseudo: application.pseudo ?? "toi", taille: 64, avatar: application.profilSocial?.avatar).padding(3)
                        Text("Toi").font(.system(size: 15, weight: .bold))
                    }
                    Text("VS").font(.system(size: 15, weight: .heavy, design: .rounded)).foregroundStyle(Theme.gris)
                    VStack(spacing: 6) {
                        BulleGymbro(pseudo: pseudo, taille: 64, avatar: modele.profils[pseudo.lowercased()]?.avatar, cadre: f.aujourdHui ? "or" : nil).padding(3)
                        Text("@" + pseudo).font(.system(size: 15, weight: .bold))
                    }
                }
                if let bio = modele.profils[pseudo.lowercased()]?.bio, !bio.isEmpty {
                    Text(bio).font(.callout).multilineTextAlignment(.center)
                }
                VStack(spacing: 3) {
                    let ligne1 = [f.depuis.isEmpty ? "" : "Membre depuis " + f.depuis, f.palier].filter { !$0.isEmpty }
                    if !ligne1.isEmpty { Text(ligne1.joined(separator: " · ")) }
                    Text(f.ceMois + " · " + f.serie)
                }
                .font(.caption).foregroundStyle(Theme.gris).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
    }

    private func semaine(_ f: FaceAFace) -> some View {
        Section {
            Text(gras(f.verdict)).font(.system(size: 15)).frame(maxWidth: .infinity)
                .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
            HStack {
                Text("Toi").frame(maxWidth: .infinity, alignment: .leading)
                Text("@" + pseudo).frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.caption.weight(.semibold)).foregroundStyle(Theme.gris)
            ForEach(f.lignes, id: \.libelle) { l in
                HStack {
                    Text(l.moi).fontWeight(l.moiGagne ? .heavy : .regular).foregroundStyle(l.moiGagne ? Theme.oliveTexte : .primary).frame(maxWidth: .infinity, alignment: .leading)
                    Text(l.libelle).font(.caption).foregroundStyle(Theme.gris)
                    Text(l.lui).fontWeight(l.luiGagne ? .heavy : .regular).foregroundStyle(l.luiGagne ? Theme.brun : .primary).frame(maxWidth: .infinity, alignment: .trailing)
                }
                .font(.system(size: 16)).monospacedDigit()
            }
        } header: { Text("Cette semaine") }
    }

    private func regularite(_ f: FaceAFace) -> some View {
        Section {
            HStack(alignment: .top) {
                chiffre(f.moyenneLui, "séances / sem. pour @" + pseudo)
                chiffre(f.moyenneMoi, "pour toi")
                if f.dureeMoyenne > 0 { chiffre("\(f.dureeMoyenne) min", "par séance") }
            }
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(Array(f.colonnes.enumerated()), id: \.offset) { _, c in
                    VStack(spacing: 4) {
                        HStack(alignment: .bottom, spacing: 2) {
                            RoundedRectangle(cornerRadius: 2).fill(Theme.olive).frame(width: 9, height: max(2, 56 * CGFloat(c.moi) / 100))
                            RoundedRectangle(cornerRadius: 2).fill(Theme.brun).frame(width: 9, height: max(2, 56 * CGFloat(c.lui) / 100))
                        }
                        .frame(height: 56, alignment: .bottom)
                        Text("\(c.jour)").font(.system(size: 10.5, weight: c.courante ? .bold : .regular)).foregroundStyle(c.courante ? .primary : Theme.gris)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            HStack(spacing: 14) {
                Label("Toi", systemImage: "circle.fill").foregroundStyle(Theme.oliveTexte)
                Label("@" + pseudo, systemImage: "circle.fill").foregroundStyle(Theme.brun)
            }
            .labelStyle(LegendeFiche()).font(.caption)
        } header: { Text("Régularité · 8 semaines") }
    }

    private func chiffre(_ v: String, _ legende: String) -> some View {
        VStack(spacing: 2) {
            Text(v).font(.system(size: 20, weight: .heavy, design: .rounded)).monospacedDigit()
            Text(legende).font(.system(size: 11)).foregroundStyle(Theme.gris).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private func records(_ f: FaceAFace) -> some View {
        Section {
            ForEach(Array(f.records.enumerated()), id: \.offset) { _, r in
                HStack(spacing: 10) {
                    Image(systemName: "trophy.fill").foregroundStyle(Theme.oliveTexte).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(r.nom).font(.system(size: 15, weight: .semibold))
                        Text(r.detail).font(.caption).foregroundStyle(Theme.gris)
                    }
                    Spacer()
                    Text(r.valeur).font(.system(size: 15, weight: .bold)).monospacedDigit()
                }
            }
            if !f.recordsPlus.isEmpty { Text(f.recordsPlus).font(.caption).foregroundStyle(Theme.gris) }
        } header: { Text("Ses records · 30 jours") }
    }

    private func muscles(_ f: FaceAFace) -> some View {
        Section {
            HStack {
                Spacer()
                Text("Sa part").frame(width: 56, alignment: .trailing)
                Text("Toi").frame(width: 44, alignment: .trailing)
            }
            .font(.caption.weight(.semibold)).foregroundStyle(Theme.gris)
            ForEach(f.muscles, id: \.nom) { m in
                HStack(spacing: 8) {
                    Text(m.nom).font(.system(size: 14)).frame(width: 96, alignment: .leading).lineLimit(1).minimumScaleFactor(0.8)
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.gris.opacity(0.15))
                            Capsule().fill(Theme.brun).frame(width: g.size.width * CGFloat(m.largeur) / 100)
                        }
                    }
                    .frame(height: 8)
                    Text("\(m.part) %").font(.system(size: 13, weight: .bold)).monospacedDigit().frame(width: 48, alignment: .trailing)
                    Text("\(m.maPart) %").font(.system(size: 12)).foregroundStyle(Theme.gris).monospacedDigit().frame(width: 44, alignment: .trailing)
                }
            }
        } header: { Text("Muscles travaillés · 30 jours") }
    }

    private func duels(_ f: FaceAFace) -> some View {
        Section {
            Text(gras(f.bilanDuels)).font(.system(size: 15))
            ForEach(Array((toutLeDuel ? f.duels : Array(f.duels.prefix(4))).enumerated()), id: \.offset) { _, d in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(d.nom).font(.system(size: 15, weight: .semibold))
                        Spacer()
                        if !d.ecart.isEmpty {
                            Text(d.ecart).font(.system(size: 12, weight: .heavy)).foregroundStyle(d.ecart.hasPrefix("+") ? Theme.oliveTexte : Theme.alerte)
                        }
                    }
                    GeometryReader { g in
                        HStack(spacing: 2) {
                            Capsule().fill(Theme.olive).frame(width: max(0, g.size.width * CGFloat(d.part) / 100 - 1))
                            Capsule().fill(Theme.brun)
                        }
                    }
                    .frame(height: 8)
                    HStack {
                        Text(d.moi).fontWeight(d.moiGagne ? .heavy : .regular)
                        Spacer()
                        Text(d.lui).fontWeight(d.luiGagne ? .heavy : .regular)
                    }
                    .font(.system(size: 13)).monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
            if f.duels.count > 4 { Button(toutLeDuel ? "Réduire" : "Voir les \(f.duels.count - 4) autres") { toutLeDuel.toggle() } }
            Text("1RM estimé, meilleure série des 90 derniers jours").font(.caption).foregroundStyle(Theme.gris)
        } header: { Text("Vos exercices communs") }
    }

    private func seances(_ f: FaceAFace) -> some View {
        Section {
            ForEach(Array(f.seances.enumerated()), id: \.offset) { _, s in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(s.titre).font(.system(size: 16, weight: .bold))
                        Spacer()
                        if s.record { MotAvecSymbole(symbole: "trophy.fill", mot: "Record").font(.system(size: 12, weight: .heavy)).foregroundStyle(Theme.oliveTexte) }
                    }
                    Text(s.infos).font(.caption).foregroundStyle(Theme.gris)
                    ForEach(Array(s.exos.enumerated()), id: \.offset) { _, e in
                        HStack {
                            Text(e.nom).font(.system(size: 14)).lineLimit(1)
                            Spacer(minLength: 8)
                            Text(e.meilleure).font(.system(size: 13, weight: .semibold)).monospacedDigit()
                            Text(e.series).font(.system(size: 12)).foregroundStyle(Theme.gris)
                        }
                    }
                    if !s.plus.isEmpty { Text(s.plus).font(.caption).foregroundStyle(Theme.gris) }
                }
                .padding(.vertical, 3)
            }
        } header: { Text("Ses dernières séances") }
    }
}

/// Une pastille de couleur devant sa légende.
private struct LegendeFiche: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.font(.system(size: 8))
            configuration.title.foregroundStyle(Theme.gris)
        }
    }
}
