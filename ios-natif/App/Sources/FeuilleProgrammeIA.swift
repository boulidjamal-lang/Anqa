import SwiftUI
import AskesisCoeur

/// « Programme par IA » : sept étapes de questions, un récapitulatif, l'IA qui compose, les programmes proposés que l'on coche
/// avant de les ajouter. Rien n'est ajouté sans validation.
struct FeuilleProgrammeIA: View {
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var modele: ModeleProgrammeIA?
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Group {
                if let modele { contenu(modele) } else { ProgressView() }
            }
            .background(Theme.fond)
            .navigationTitle("Programme par IA")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { fermer() }.fontWeight(.semibold) } }
            .scrollDismissesKeyboard(.interactively)
        }
        .accordIA()
        .alerteIA(modele?.alerteIA) { modele?.oublierAlerteIA() }
        .alert("Programme par IA", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: { Text(message ?? "") }
        .task {
            guard modele == nil else { return }
            let m = ModeleProgrammeIA(application: application)
            modele = m
            await preparerDemonstration(m)
        }
    }

    /// Pour les captures : un questionnaire rempli à une étape donnée, le récapitulatif, ou les programmes proposés.
    private func preparerDemonstration(_ m: ModeleProgrammeIA) async {
        guard let d = demonstration, d.hasPrefix("programme-ia") else { return }
        m.choisirObjectif("muscle"); m.choisirNiveau("intermediaire")
        m.basculerJour("lu"); m.basculerJour("me"); m.basculerJour("ve"); m.choisirSplit("haut_bas")
        m.choisirPriorite("pectoraux", "priorite"); m.choisirPriorite("biceps", "maintenir")
        m.choisirSommeil("7 à 8 h"); m.choisirStress("2")
        switch d {
        case "programme-ia": m.aller(5)
        case "programme-ia-recap": m.aller(8)
        case "programme-ia-resultat":
            m.aller(8)
            await m.lancer()
        default: break
        }
    }

    @ViewBuilder
    private func contenu(_ m: ModeleProgrammeIA) -> some View {
        switch m.etat {
        case .formulaire: formulaire(m)
        case .enCours:
            VStack(spacing: 14) {
                ProgressView().controlSize(.large)
                Text("L'IA compose ton programme…").font(.headline)
                Text("Tu peux quitter l'appli : l'analyse continue.").font(.footnote).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .resultats: resultats(m)
        }
    }

    // MARK: Le questionnaire

    private func formulaire(_ m: ModeleProgrammeIA) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                entete(m)
                switch m.etape {
                case 1: etape1(m)
                case 2: etape2(m)
                case 3: etape3(m)
                case 4: etape4(m)
                case 5: etape5(m)
                case 6: etape6(m)
                case 7: etape7(m)
                default: recapitulatif(m)
                }
            }
            .padding(16)
        }
    }

    private func entete(_ m: ModeleProgrammeIA) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(m.compteur).font(.caption.weight(.semibold)).opacity(0.9)
            Text(m.section).font(.title2.weight(.bold))
            Text("Ton programme sur mesure, en 3 minutes.").font(.footnote).opacity(0.9)
            ProgressView(value: m.avancement).tint(.white)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(LinearGradient(colors: [Color(red: 0.43, green: 0.16, blue: 0.85), Color(red: 0.31, green: 0.27, blue: 0.90), Color(red: 0.03, green: 0.57, blue: 0.70)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func carte<C: View>(@ViewBuilder _ contenu: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12, content: contenu)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Theme.carte, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func titre(_ t: String) -> some View { Text(t).font(.headline) }
    private func facultatif(_ t: String) -> some View { (Text(t).font(.subheadline.weight(.semibold)) + Text("  facultatif").font(.caption).foregroundColor(.secondary)) }

    /// Une réponse parmi plusieurs, en puces.
    private func puces(_ valeurs: [(cle: String, libelle: String)], choix: String?, colonnes: Int = 2, action: @escaping (String) -> Void) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: colonnes), spacing: 8) {
            ForEach(valeurs, id: \.cle) { v in
                Button { action(v.cle) } label: {
                    Text(v.libelle).font(.subheadline).multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 40)
                        .foregroundStyle(choix == v.cle ? Theme.surAccent : Color.primary)
                        .background(choix == v.cle ? Theme.accent : Theme.champ, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(choix == v.cle ? .isSelected : [])
            }
        }
    }

    private func erreur(_ m: ModeleProgrammeIA, _ n: Int) -> some View {
        Group { if let e = m.erreurs[n] { Text(e).font(.footnote).foregroundStyle(Theme.alerte) } }
    }

    private func navigation(_ m: ModeleProgrammeIA, retour: Int?, suite: Int, libelle: String = "Continuer") -> some View {
        HStack(spacing: 12) {
            if let retour { Button("Retour") { m.aller(retour) }.buttonStyle(.bordered) }
            Button { m.suivant(suite) } label: { Text(libelle).fontWeight(.semibold).frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
        }
    }

    private func etape1(_ m: ModeleProgrammeIA) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Qu'est-ce que tu vises ?").font(.title3.weight(.bold))
            Text("7 étapes, 3 minutes. Seuls l'objectif, l'expérience et les jours sont obligatoires. Rien n'est ajouté sans ta validation.").font(.footnote).foregroundStyle(.secondary)
            carte {
                titre("Objectif principal")
                puces(ProgrammeIA.objectifs.map { ($0.cle, $0.court) }, choix: m.reponses.objectif) { m.choisirObjectif($0) }
            }
            carte {
                facultatif("Pour quand ?")
                puces(ProgrammeIA.echeances.map { ($0, $0.isEmpty ? "Pas de date" : $0) }, choix: m.reponses.echeance, colonnes: 4) { m.choisirEcheance($0) }
            }
            carte {
                facultatif("Ton objectif en une phrase")
                TextField("ex. des épaules plus larges et 10 tractions d'ici l'été", text: Binding(get: { m.reponses.phrase }, set: { m.reponses.phrase = $0 }), axis: .vertical).lineLimit(2...4).champDeSaisie()
            }
            erreur(m, 1)
            navigation(m, retour: nil, suite: 2)
        }
    }

    private func etape2(_ m: ModeleProgrammeIA) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Où en es-tu ?").font(.title3.weight(.bold))
            carte {
                titre("Expérience en musculation")
                ForEach(ProgrammeIA.niveaux, id: \.cle) { n in
                    Button { m.choisirNiveau(n.cle) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(n.court).font(.subheadline.weight(.semibold))
                            Text(n.sous).font(.caption).opacity(0.85)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                        .foregroundStyle(m.reponses.niveau == n.cle ? Theme.surAccent : Color.primary)
                        .background(m.reponses.niveau == n.cle ? Theme.accent : Theme.champ, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            carte {
                facultatif("Tes charges actuelles")
                Text("Ta meilleure série récente (poids × reps), pour proposer tes charges. Tractions : lest en kg, 0 au poids du corps.").font(.caption).foregroundStyle(.secondary)
                ForEach(m.reponses.charges.indices, id: \.self) { i in
                    HStack(spacing: 8) {
                        Text(m.reponses.charges[i].nom).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                        TextField("kg", text: Binding(get: { m.reponses.charges[i].kg }, set: { m.reponses.charges[i].kg = $0 })).keyboardType(.decimalPad).multilineTextAlignment(.center).frame(width: 64, height: 36).background(Theme.champ, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Text("×").foregroundStyle(.secondary)
                        TextField("rép.", text: Binding(get: { m.reponses.charges[i].reps }, set: { m.reponses.charges[i].reps = $0 })).keyboardType(.numberPad).multilineTextAlignment(.center).frame(width: 56, height: 36).background(Theme.champ, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
                if m.chargesAuto { Text("Pré-rempli d'après tes séances des 8 dernières semaines : corrige si besoin.").font(.caption).foregroundStyle(.secondary) }
            }
            erreur(m, 2)
            navigation(m, retour: 1, suite: 3)
        }
    }

    private func etape3(_ m: ModeleProgrammeIA) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Quand t'entraînes-tu ?").font(.title3.weight(.bold))
            carte {
                titre("Tes jours d'entraînement")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                    ForEach(ProgrammeIA.jours, id: \.cle) { j in
                        let on = m.reponses.jours.contains(j.cle)
                        Button { m.basculerJour(j.cle) } label: {
                            Text(j.court).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 40)
                                .foregroundStyle(on ? Theme.surAccent : Color.primary)
                                .background(on ? Theme.accent : Theme.champ, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(j.long)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
            carte {
                titre("Durée d'une séance")
                puces(ProgrammeIA.durees.map { (String($0), "\($0) min") }, choix: m.reponses.duree.map(String.init), colonnes: 5) { m.choisirDuree(Int($0) ?? 60) }
            }
            carte {
                titre("Répartition (split)")
                ForEach(ProgrammeIA.splits, id: \.cle) { s in
                    Button { m.choisirSplit(s.cle) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.cle == "autre" ? "Laisse l'IA choisir" : s.nom).font(.subheadline.weight(.semibold))
                            Text(s.sous).font(.caption).opacity(0.85)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                        .foregroundStyle(m.reponses.split == s.cle ? Theme.surAccent : Color.primary)
                        .background(m.reponses.split == s.cle ? Theme.accent : Theme.champ, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            erreur(m, 3)
            navigation(m, retour: 2, suite: 4)
        }
    }

    private func etape4(_ m: ModeleProgrammeIA) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Avec quoi ?").font(.title3.weight(.bold))
            carte {
                Button { m.basculerSalleComplete() } label: {
                    Text("Salle complète (tout le matériel)").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(m.salleComplete ? Theme.surAccent : Color.primary)
                        .background(m.salleComplete ? Theme.accent : Theme.champ, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(Bibliotheque.materiels, id: \.cle) { x in
                        let on = m.reponses.materiels.contains(x.cle)
                        Button { m.basculerMateriel(x.cle) } label: {
                            Text(x.nom).font(.subheadline).multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 40)
                                .foregroundStyle(on ? Theme.surAccent : Color.primary)
                                .background(on ? Theme.accent : Theme.champ, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                Text("Rien de coché = tout le matériel de la bibliothèque, comme « Salle complète ».").font(.caption).foregroundStyle(.secondary)
            }
            navigation(m, retour: 3, suite: 5)
        }
    }

    private func etape5(_ m: ModeleProgrammeIA) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Quels muscles mettre en avant ?").font(.title3.weight(.bold))
            Text("**Priorité** : plus de séries, en début de séance (2 muscles au maximum). **Maintenir** : le minimum pour ne rien perdre. Tout le reste en **Normal**.").font(.footnote).foregroundStyle(.secondary)
            carte {
                ForEach(ModeleProgrammeIA.muscles, id: \.cle) { g in
                    HStack(spacing: 10) {
                        Text(g.nom).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                        Picker(g.nom, selection: Binding(get: { m.reponses.priorite(g.cle) }, set: { m.choisirPriorite(g.cle, $0) })) {
                            ForEach(ProgrammeIA.priorites, id: \.cle) { p in Text(p.libelle).tag(p.cle) }
                        }
                        .pickerStyle(.segmented).frame(width: 230)
                    }
                }
                Text(m.compteurPriorites).font(.caption).foregroundStyle(.secondary)
            }
            navigation(m, retour: 4, suite: 6)
        }
    }

    private func etape6(_ m: ModeleProgrammeIA) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Des exercices en tête ?").font(.title3.weight(.bold))
            carte {
                facultatif("À garder absolument")
                TextField("ex. développé couché, tractions, soulevé de terre…", text: Binding(get: { m.reponses.inclure }, set: { m.reponses.inclure = $0 }), axis: .vertical).lineLimit(2...4).champDeSaisie()
                facultatif("À éviter")
                TextField("ex. squat, rien au sol…", text: Binding(get: { m.reponses.exclure }, set: { m.reponses.exclure = $0 }), axis: .vertical).lineLimit(2...4).champDeSaisie()
            }
            navigation(m, retour: 5, suite: 7)
        }
    }

    private func etape7(_ m: ModeleProgrammeIA) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Ta récupération").font(.title3.weight(.bold))
            carte {
                titre("Sommeil, en moyenne")
                puces(ProgrammeIA.sommeils.map { ($0, $0.replacingOccurrences(of: "moins de ", with: "< ").replacingOccurrences(of: "plus de ", with: "") + ($0.hasPrefix("plus") ? " +" : "")) }, choix: m.reponses.sommeil, colonnes: 4) { m.choisirSommeil($0) }
            }
            carte {
                titre("Stress au quotidien")
                puces((1...5).map { (String($0), String($0)) }, choix: m.reponses.stress, colonnes: 5) { m.choisirStress($0) }
                HStack { Text("calme"); Spacer(); Text("très stressé") }.font(.caption).foregroundStyle(.secondary)
            }
            carte {
                titre("Une zone qui te gêne ?")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(ProgrammeIA.limitesProposees, id: \.self) { l in
                        let on = l == "aucune" ? m.aucuneGene : m.reponses.limites.contains(l)
                        Button { m.basculerLimite(l) } label: {
                            Text(l == "aucune" ? "Aucune" : l.prefix(1).uppercased() + l.dropFirst()).font(.subheadline).frame(maxWidth: .infinity, minHeight: 40)
                                .foregroundStyle(on ? Theme.surAccent : Color.primary)
                                .background(on ? Theme.accent : Theme.champ, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
            carte {
                facultatif("Précisions")
                TextField("ex. épaule droite qui tire au développé, séances courtes le matin…", text: Binding(get: { m.reponses.notes }, set: { m.reponses.notes = $0 }), axis: .vertical).lineLimit(2...4).champDeSaisie()
            }
            Text("L'IA écarte les mouvements qui chargent une zone sensible. Ce n'est pas un avis médical : si une douleur persiste, parles-en à un professionnel de santé.").font(.footnote).foregroundStyle(.secondary)
            navigation(m, retour: 6, suite: 8, libelle: "Voir le récapitulatif")
        }
    }

    private func recapitulatif(_ m: ModeleProgrammeIA) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("On a bien compris ?").font(.title3.weight(.bold))
            Text("Vérifie avant de lancer l'IA. « Modifier » te ramène à l'étape concernée.").font(.footnote).foregroundStyle(.secondary)
            carte {
                ForEach(m.recapitulatif) { b in
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(b.titre).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            Text(b.texte).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        Button("Modifier") { m.aller(b.etape) }.font(.subheadline)
                    }
                    if b.etape != 7 { Divider() }
                }
            }
            if let e = m.erreur { Text(e).font(.footnote).foregroundStyle(Theme.alerte).padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Theme.alerte.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous)) }
            HStack(spacing: 12) {
                Button("Retour") { m.aller(7) }.buttonStyle(.bordered)
                Button { Task { await m.lancer() } } label: { Text("Créer mon programme").fontWeight(.semibold).frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
            }
        }
    }

    // MARK: Les programmes proposés

    private func resultats(_ m: ModeleProgrammeIA) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !m.explication.isEmpty {
                    carte {
                        titre("Pourquoi ce programme")
                        ForEach(Array(m.explication.enumerated()), id: \.offset) { _, t in
                            HStack(alignment: .firstTextBaseline, spacing: 8) { Text("•").foregroundStyle(Theme.accent); Text(t).font(.subheadline).fixedSize(horizontal: false, vertical: true) }
                        }
                    }
                }
                if let v = m.volume {
                    carte {
                        HStack { titre(v.titre); Spacer(); Text(v.total).font(.headline).monospacedDigit() }
                        Text(v.note).font(.caption).foregroundStyle(.secondary)
                        ForEach(v.lignes) { l in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack { Text(l.nom).font(.subheadline.weight(.semibold)); Spacer(); Text(l.resume).font(.caption).foregroundStyle(TeintesZones.texte(l.zone)) }
                                BarreZone(ligne: l)
                                Text(l.phrase).font(.caption2).foregroundStyle(.secondary)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                Text("Les programmes").font(.headline)
                Text("Décoche ce que tu ne veux pas ajouter, puis valide. Tout reste modifiable ensuite.").font(.footnote).foregroundStyle(.secondary)
                ForEach(m.propositions) { p in
                    Button { m.basculer(p.id) } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 10) {
                                Image(systemName: m.retenus.contains(p.id) ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(m.retenus.contains(p.id) ? Theme.accent : Color.secondary)
                                Text(p.nom).font(.headline)
                                Spacer()
                            }
                            ForEach(Array(m.lignes(p).enumerated()), id: \.offset) { _, l in
                                Text(l).font(.footnote).foregroundStyle(.secondary).monospacedDigit().padding(.leading, 34)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(14)
                        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(m.retenus.contains(p.id) ? .isSelected : [])
                }
                HStack(spacing: 12) {
                    Button("Modifier mes réponses") { m.retourAuRecap() }.buttonStyle(.bordered)
                    Button {
                        if let e = m.ajouter() { message = e } else { fermer() }
                    } label: { Text("Ajouter").fontWeight(.semibold).frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
                }
            }
            .padding(16)
        }
    }
}

/// La barre d'un muscle : ses cinq tronçons colorés, remplis jusqu'aux séries.
struct BarreZone: View {
    let ligne: ProgresZones.LigneSemaine

    var body: some View {
        GeometryReader { g in
            let total = Swift.max(1, ligne.troncons.reduce(0) { $0 + $1.poids })
            let utile = Swift.max(0, g.size.width - 3 * Double(ligne.troncons.count - 1))
            HStack(spacing: 3) {
                ForEach(Array(ligne.troncons.enumerated()), id: \.offset) { _, t in
                    let w = utile * t.poids / total
                    ZStack(alignment: .leading) {
                        Capsule().fill(TeintesZones.fond(t.zone).opacity(0.25))
                        Capsule().fill(TeintesZones.fond(t.zone)).frame(width: w * t.remplissage)
                    }
                    .frame(width: w)
                }
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}
