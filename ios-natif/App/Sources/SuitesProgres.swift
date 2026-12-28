import SwiftUI
import AskesisCoeur

/// Les chiffres qu'ouvre un détail de Progrès : une page par sujet, en cartes comme dans le reste de l'app.
struct SuiteProgres: View {
    let lieu: LieuProgres
    let modele: ModeleProgres
    let gestes: GestesProgres

    var body: some View {
        List {
            if lieu.suitLaPeriode, case .perso = modele.periode {
                Section { PlageChoisie(modele: modele) }
            }
            cartes
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(EcartOnglet.cartes)
        .contentMargins(.top, 6, for: .scrollContent)
    }

    @ViewBuilder
    private var cartes: some View {
        switch lieu {
        case .composition: if let corps = modele.corps { SectionsComposition(corps: corps, mesurer: gestes.noter(mensurations: false)) }
        case .mensurations: if let corps = modele.corps { SectionMensurations(corps: corps, mesurer: gestes.noter(mensurations: true)) }
        case .proteines: if let repas = modele.repas { SectionsMesureRepas(repas: repas, cle: "p", tuile: "Protéines", dates: modele.resume) }
        case .eau: if let repas = modele.repas { SectionsMesureRepas(repas: repas, cle: "eau", tuile: "Eau / jour", dates: modele.resume) }
        case .macros: if let repas = modele.repas { SectionsMacros(repas: repas) }
        case .aliments: if let repas = modele.repas { SectionAliments(repas: repas) }
        case .regularite: SectionRegularite(modele: modele)
        case .chiffres: if let repas = modele.repas { SectionsChiffresRepas(repas: repas, dates: modele.resume) }
        default: autresCartes
        }
    }

    @ViewBuilder
    private var autresCartes: some View {
        switch lieu {
        case .muscles: if let zones = modele.zones { SectionsZones(zones: zones, personnalisees: gestes.zonesPersonnalisees, regler: gestes.zones) }
        case .records: if let force = modele.detailForce { SectionsRecords(force: force) }
        case .niveau: if let muscu = modele.muscu { SectionNiveau(muscu: muscu) }
        case .exercice: if let muscu = modele.muscu { SectionsProgression(muscu: muscu) { modele.choisir(exercice: $0) } }
        case .seances: if let muscu = modele.muscu { SectionsSeances(muscu: muscu, dates: modele.resume, ouvrir: gestes.programme) }
        case .pas: if let cardio = modele.cardio { SectionPas(cardio: cardio, dates: modele.resume) }
        case .minutes: if let cardio = modele.cardio { SectionsMinutes(cardio: cardio, dates: modele.resume) }
        case .allure: if let cardio = modele.cardio { SectionsAllure(cardio: cardio) { modele.choisir(sport: $0) } }
        default: EmptyView()
        }
    }
}

/// Ce qu'une carte dit quand elle n'a rien à montrer.
private struct RienDeNote: View {
    let texte: String
    init(_ texte: String) { self.texte = texte }

    var body: some View {
        Text(texte).font(.subheadline).foregroundStyle(Theme.gris)
    }
}

// MARK: Poids

/// La masse grasse et le muscle, chacun sa courbe.
private struct SectionsComposition: View {
    let corps: ProgresCorps
    let mesurer: (() -> Void)?

    var body: some View {
        ForEach(Array(corps.compo.enumerated()), id: \.offset) { rang, compo in
            if !compo.vide {
                Section(compo.nom) { CaseCompo(compo: compo, etiquettes: corps.etiquettes, couleur: rang == 0 ? Theme.brun : Theme.olive) }
            }
        }
        Section {
            if corps.sansCompo { RienDeNote(corps.noteCompo) }
            if let mesurer { Button(action: mesurer) { Label("Noter mes mesures du jour", systemImage: "plus") } }
        } footer: {
            if !corps.sansCompo { Text(corps.noteCompo) }
        }
    }
}

/// Les tours de taille, de bras, de cuisses… et ce qui a changé.
private struct SectionMensurations: View {
    let corps: ProgresCorps
    let mesurer: (() -> Void)?

    var body: some View {
        Section {
            if let vide = corps.mensurationsVide { RienDeNote(vide) }
            ForEach(corps.mensurations) { mesure in
                HStack(spacing: 10) {
                    Text(mesure.nom)
                    Spacer(minLength: 8)
                    Text(mesure.valeur)
                        .fontWeight(.semibold)
                        .monospacedDigit()
                    if !mesure.ecart.isEmpty {
                        Text(mesure.ecart)
                            .font(.footnote.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(TeinteSens.couleur(mesure.sens))
                            .frame(minWidth: 62, alignment: .trailing)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            if let mesurer {
                Button(action: mesurer) { Label(corps.mensurations.isEmpty ? "Ajouter des mesures" : "Noter mes mesures du jour", systemImage: "plus") }
            }
        } footer: {
            if !corps.mensurations.isEmpty { Text(ProgresCorps.legendeMensurations) }
        }
    }
}

// MARK: Repas

/// La couleur d'une macro, des calories ou de l'eau.
private enum TeinteRepas {
    static func couleur(_ cle: String) -> Color {
        switch cle {
        case "p": return Theme.proteines
        case "c": return Theme.glucides
        case "f": return Theme.lipides
        case "eau": return Theme.eau
        default: return Theme.olive
        }
    }
}

/// Une courbe des repas, jour après jour, face à son objectif.
private struct CourbeDesRepas: View {
    let repas: ProgresRepas
    let cle: String

    var body: some View {
        if let c = repas.courbes.first(where: { $0.cle == cle }) {
            CourbeObjectif(etiquettes: repas.etiquettes, valeurs: c.valeurs, objectifs: c.objectifs, weekEnds: repas.weekEnds, nom: c.nom, unite: c.unite, couleur: TeinteRepas.couleur(c.cle))
                .frame(height: 220)
                .padding(.vertical, 4)
                .accessibilityLabel("\(c.nom) : chaque jour de la période, face à l'objectif")
        }
    }
}

/// Une seule mesure (les protéines, l'eau) : son chiffre, sa courbe.
private struct SectionsMesureRepas: View {
    let repas: ProgresRepas
    let cle: String
    /// Le titre de sa tuile parmi les chiffres des repas.
    let tuile: String
    let dates: String

    var body: some View {
        if let c = repas.cles.first(where: { $0.titre == tuile }) {
            Section { TuileCle(cle: c).memeHauteur().ligneDeCartes() } footer: { Text(dates) }
        }
        Section("Jour après jour") {
            if repas.courbes.contains(where: { $0.cle == cle && $0.valeurs.contains { ($0 ?? 0) > 0 } }) {
                CourbeDesRepas(repas: repas, cle: cle)
                Text(ProgresRepas.legende).font(.footnote).foregroundStyle(Theme.gris)
            } else {
                RienDeNote(cle == "eau" ? "Note ton eau sur Jour pour la voir ici." : "Note tes repas pour les voir ici.")
            }
        }
    }
}

/// La part de chaque macro, puis les glucides et les lipides jour après jour.
private struct SectionsMacros: View {
    let repas: ProgresRepas
    @State private var courbe = "c"

    var body: some View {
        Section(ProgresRepas.titreRepartition) {
            if let vide = repas.repartitionVide {
                RienDeNote(vide)
            } else {
                BarreRepartition(parts: repas.repartition.map { (couleur: TeinteRepas.couleur($0.cle), poids: $0.kcal) })
                    .frame(height: 14)
                    .padding(.vertical, 4)
                    .accessibilityLabel(repas.repartition.map(\.court).joined(separator: ", "))
                ForEach(repas.repartition) { part in
                    HStack(spacing: 8) {
                        Circle().fill(TeinteRepas.couleur(part.cle)).frame(width: 10, height: 10)
                        Text(part.texte).font(.subheadline).monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        if repas.repartitionVide == nil {
            Section("Jour après jour") {
                Picker("Courbe affichée", selection: $courbe) {
                    Text("Glucides").tag("c")
                    Text("Lipides").tag("f")
                }
                .pickerStyle(.segmented)
                CourbeDesRepas(repas: repas, cle: courbe)
                Text(ProgresRepas.legende).font(.footnote).foregroundStyle(Theme.gris)
            }
        }
    }
}

/// Les aliments les plus mangés de la période, et ce qu'ils apportent.
private struct SectionAliments: View {
    let repas: ProgresRepas

    var body: some View {
        Section(ProgresRepas.titreAliments) {
            if let vide = repas.alimentsVide { RienDeNote(vide) }
            ForEach(repas.aliments) { aliment in
                HStack(spacing: 12) {
                    PuceAliment(nom: aliment.nom)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(aliment.nom) · \(aliment.fois) fois").font(.subheadline.weight(.medium))
                        Text(aliment.part).font(.footnote).foregroundStyle(Theme.gris)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// La série en cours, et vingt semaines de jours notés et d'objectifs atteints.
private struct SectionRegularite: View {
    let modele: ModeleProgres
    @Environment(Application.self) private var application
    @State private var regularite: Vitrine.Regularite?

    var body: some View {
        Section {
            if let resume = modele.synthese {
                if resume.serie.isEmpty {
                    Text(resume.serieSuite).font(.subheadline)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        MotAvecSymbole(symbole: "flame.fill", mot: resume.serie.replacingOccurrences(of: "🔥 ", with: "")).font(.subheadline.weight(.bold))
                        Text(resume.serieSuite).font(.footnote).foregroundStyle(Theme.gris)
                    }
                }
            }
            if let regularite {
                GrilleRegularite(regularite: regularite, titre: false)
            } else {
                Color.clear.frame(height: 150)
            }
        }
        .task(id: application.version) { regularite = modele.regularite() }
    }
}

/// Tous les chiffres des repas : les moyennes et leur évolution, le week-end, chaque courbe.
private struct SectionsChiffresRepas: View {
    let repas: ProgresRepas
    let dates: String
    @State private var courbe = "kcal"

    var body: some View {
        if let vide = repas.vide {
            Section { RienDeNote(vide) }
        } else {
            Section { tuiles } footer: { Text(dates) }
        }
        if let constat = repas.constat {
            Section {
                HStack(alignment: .top, spacing: 12) {
                    TuileIcone(symbole: "calendar", taille: 34)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(constat.titre).font(.subheadline.weight(.semibold))
                        Text(constat.texte).font(.footnote).foregroundStyle(Theme.gris)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        Section("Jour après jour") {
            Picker("Courbe affichée", selection: $courbe) {
                ForEach(repas.courbes) { c in
                    // « Calories » ne tenait pas sur un petit iPhone.
                    Text(c.cle == "kcal" ? "kcal" : c.onglet).tag(c.cle)
                }
            }
            .pickerStyle(.segmented)
            CourbeDesRepas(repas: repas, cle: courbe)
            Text(ProgresRepas.legende).font(.footnote).foregroundStyle(Theme.gris)
        }
    }

    /// Deux par ligne ; « Jours notés » prend toute la largeur.
    private var tuiles: some View {
        let etroites = repas.cles.filter { !$0.large }
        return VStack(spacing: 12) {
            ForEach(Array(stride(from: 0, to: etroites.count, by: 2)), id: \.self) { rang in
                HStack(alignment: .top, spacing: 12) {
                    TuileCle(cle: etroites[rang])
                    if rang + 1 < etroites.count { TuileCle(cle: etroites[rang + 1]) } else { Color.clear.frame(maxWidth: .infinity) }
                }
                .memeHauteur()
            }
            ForEach(repas.cles.filter { $0.large }) { cle in
                TuileCle(cle: cle).memeHauteur()
            }
        }
        .ligneDeCartes()
    }
}

// MARK: Force

/// Les records battus sur la période, puis la meilleure série des autres exercices.
private struct SectionsRecords: View {
    let force: DetailForce

    var body: some View {
        let battus = force.palmares.filter(\.battu), autres = force.palmares.filter { !$0.battu }
        if force.palmares.isEmpty {
            Section { RienDeNote("Ta première séance pose tes premiers records.") }
        }
        if !battus.isEmpty {
            Section(force.titreBattus) { ForEach(battus) { ligne($0) } }
        }
        if !autres.isEmpty {
            Section(battus.isEmpty ? "Tes meilleures séries" : "Tes autres meilleures séries") { ForEach(autres) { ligne($0) } }
        }
    }

    private func ligne(_ record: DetailForce.Record) -> some View {
        HStack(spacing: 10) {
            if record.battu { TuileIcone(symbole: "trophy.fill", taille: 32) }
            VStack(alignment: .leading, spacing: 2) {
                Text(record.nom).font(.subheadline.weight(.medium))
                Text(record.quand).font(.footnote).foregroundStyle(Theme.gris)
            }
            Spacer(minLength: 8)
            Text(record.serie)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(record.battu ? Theme.oliveTexte : Theme.encre)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

/// Le niveau de force sur les grands mouvements, face aux repères publiés.
private struct SectionNiveau: View {
    let muscu: ProgresMuscu

    var body: some View {
        Section {
            if let vide = muscu.niveauxVide { RienDeNote(vide) }
            ForEach(muscu.niveaux) { niveau in
                VStack(alignment: .leading, spacing: 4) {
                    Text(niveau.nom).font(.subheadline.weight(.semibold))
                    JaugeForce(jauge: niveau.jauge)
                }
                .padding(.vertical, 2)
            }
        } footer: {
            Text(muscu.niveauxIntro)
        }
    }
}

/// Un exercice suivi séance après séance, et les plus pratiqués d'un coup d'œil : en toucher un montre sa courbe.
private struct SectionsProgression: View {
    let muscu: ProgresMuscu
    let choisir: (String) -> Void

    var body: some View {
        if muscu.exercices.isEmpty {
            Section { RienDeNote(ProgresMuscu.progressionAucun) }
        } else {
            Section {
                Picker("Exercice", selection: Binding(get: { muscu.exercice ?? "" }, set: { choisir($0) })) {
                    ForEach(muscu.exercices) { exercice in
                        Text(exercice.nom).tag(exercice.id)
                    }
                }
                if let vide = muscu.progressionVide {
                    RienDeNote(vide)
                } else {
                    CourbeJours(etiquettes: muscu.progression.map(\.etiquette), ligne: muscu.progression.map { $0.valeur }, points: muscu.progression.map { $0.valeur },
                                nomLigne: muscu.mesure, nomPoints: muscu.mesure, unite: Self.unite(muscu.mesure), couleur: Theme.olive, compacte: true)
                        .frame(height: 220)
                        .padding(.vertical, 4)
                        .accessibilityLabel("\(muscu.mesure), séance après séance")
                    Text(muscu.mesure).font(.footnote).foregroundStyle(Theme.gris)
                }
            } footer: {
                if muscu.mesure.hasPrefix("1RM") { Text(ProgresMuscu.legendeForce) }
            }
        }
        if !muscu.force.isEmpty {
            Section("Les plus pratiqués") {
                ForEach(muscu.force) { mouvement in
                    Button { choisir(mouvement.id) } label: { LigneForce(mouvement: mouvement).contentShape(Rectangle()) }
                        .buttonStyle(.plain)
                        .accessibilityHint("Montre sa courbe")
                }
            }
        }
    }

    /// L'unité d'une mesure : « (kg) » → « kg ».
    private static func unite(_ mesure: String) -> String {
        mesure.contains("(kg)") ? "kg" : mesure.contains("secondes") ? "s" : "rép."
    }
}

/// Les séances de la période : leurs totaux, par mois, par groupe musculaire, par programme.
private struct SectionsSeances: View {
    let muscu: ProgresMuscu
    let dates: String
    /// Ouvre la dernière séance d'un programme.
    let ouvrir: ((ProgresMuscu.Programme) -> Void)?

    /// « hausse », « baisse » → la couleur d'une évolution ; le reste, discret.
    private static func sens(_ s: String) -> String { s == "hausse" ? "bon" : s == "baisse" ? "mauvais" : "" }

    var body: some View {
        Section {
            HStack(alignment: .top, spacing: 10) {
                ForEach(muscu.cles) { cle in
                    TuileChiffre(titre: cle.titre, valeur: cle.valeur, evolution: cle.evolution, sens: Self.sens(cle.sens))
                }
            }
            .memeHauteur()
            .ligneDeCartes()
        } footer: {
            Text(dates)
        }
        Section(ProgresMuscu.titreMois) {
            BarresComptes(comptes: muscu.mois, nom: "Séances")
                .frame(height: 180)
                .padding(.vertical, 4)
                .accessibilityLabel("Séances de chaque mois")
        }
        if !muscu.groupes.isEmpty {
            Section(ProgresMuscu.titreGroupes) {
                LignesComptes(comptes: muscu.groupes).padding(.vertical, 6)
            }
        }
        Section(ProgresMuscu.titreProgrammes) {
            if let vide = muscu.programmesVide { RienDeNote(vide) }
            ForEach(muscu.programmes) { programme in
                if let ouvrir {
                    Button { ouvrir(programme) } label: { ligne(programme) }
                        .buttonStyle(.plain)
                        .accessibilityHint("Ouvre la dernière séance de ce programme")
                } else {
                    ligne(programme)
                }
            }
        }
    }

    private func ligne(_ programme: ProgresMuscu.Programme) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(programme.nom).font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Text(programme.fois).font(.footnote).foregroundStyle(Theme.gris)
            }
            Text(programme.meta)
                .font(.footnote)
                .foregroundStyle(Theme.gris)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: Cardio

/// Les pas : leur moyenne, et chaque jour.
private struct SectionPas: View {
    let cardio: ProgresCardio
    let dates: String

    var body: some View {
        Section {
            if let pas = cardio.pas {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(pas)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(ProgresCardio.legendePas)
                        .font(.subheadline)
                        .foregroundStyle(Theme.gris)
                    if !cardio.evolutionPas.isEmpty {
                        Text(cardio.evolutionPas)
                            .font(.footnote.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(TeinteSens.couleur(cardio.sensPas))
                    }
                }
                .accessibilityElement(children: .combine)
            } else if let vide = cardio.pasVide {
                RienDeNote(vide)
            }
            if cardio.pasParJour.contains(where: { ($0 ?? 0) > 0 }) {
                CourbeObjectif(etiquettes: cardio.etiquettes, valeurs: cardio.pasParJour, objectifs: cardio.pasParJour.map { _ in nil }, weekEnds: [], nom: "Pas", unite: "",
                               couleur: Theme.olive)
                    .frame(height: 220)
                    .padding(.vertical, 4)
                    .accessibilityLabel("Pas de chaque jour de la période")
            }
        } footer: {
            Text(dates)
        }
    }
}

/// Les minutes : la semaine en cours, les totaux de la période, et chaque semaine par intensité.
private struct SectionsMinutes: View {
    let cardio: ProgresCardio
    let dates: String

    var body: some View {
        Section {
            HStack(spacing: 16) {
                AnneauPart(part: cardio.semaine.part, texte: cardio.semaine.pourcent)
                    .frame(width: 78, height: 78)
                VStack(alignment: .leading, spacing: 3) {
                    Text(ProgresCardio.titreSemaine)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.gris)
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(cardio.semaine.minutes)
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text(cardio.semaine.sur)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.gris)
                    }
                    Text(cardio.semaine.conseil)
                        .font(.footnote)
                        .foregroundStyle(Theme.gris)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        }
        Section {
            HStack(alignment: .top, spacing: 12) {
                ForEach(cardio.tuiles) { tuile in
                    TuileChiffre(titre: tuile.titre, valeur: tuile.valeur, unite: tuile.unite, evolution: tuile.evolution, sens: tuile.sens)
                }
            }
            .memeHauteur()
            .ligneDeCartes()
        } footer: {
            Text(dates)
        }
        Section(ProgresCardio.titreSemaines) {
            BarresSemaines(barres: cardio.barres, objectif: cardio.objectif)
                .frame(height: 220)
                .padding(.vertical, 4)
                .accessibilityLabel("Minutes de cardio par semaine, par intensité, face à l'objectif de \(Int(cardio.objectif)) minutes")
            LegendeIntensites()
            Text(cardio.noteSemaines)
                .font(.footnote)
                .foregroundStyle(Theme.gris)
        }
    }
}

/// L'allure d'un sport, sortie après sortie, et ses records.
private struct SectionsAllure: View {
    let cardio: ProgresCardio
    let choisir: (String) -> Void

    var body: some View {
        Section {
            if cardio.sports.count >= 2 {
                Picker("Activité", selection: Binding(get: { cardio.sport ?? "" }, set: { choisir($0) })) {
                    ForEach(cardio.sports) { sport in
                        Text(sport.nom).tag(sport.cle)
                    }
                }
                .pickerStyle(.segmented)
            }
            if !cardio.allureRepliee {
                CourbeAllure(points: cardio.allure, enMinutes: cardio.allureEnMinutes, nom: cardio.nomAllure)
                    .frame(height: 220)
                    .padding(.vertical, 4)
                    .accessibilityLabel("\(cardio.nomAllure) sortie après sortie")
            }
            Text(cardio.noteAllure)
                .font(.footnote)
                .foregroundStyle(Theme.gris)
        }
        Section(ProgresCardio.titreRecords) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(cardio.records) { record in
                    TuileRecord(record: record)
                }
            }
            .memeHauteur()
            .ligneDeCartes()
        }
    }
}
