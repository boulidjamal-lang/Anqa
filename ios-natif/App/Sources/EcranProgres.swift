import SwiftUI
import Charts
import UIKit
import AskesisCoeur

/// Un jour écrit AAAA-MM-JJ, en date de l'appareil (le milieu du jour) — pour les sélecteurs de date.
enum JourCivil {
    static func date(_ jour: String) -> Date? {
        let parties = jour.split(separator: "-").compactMap { Int($0) }
        guard parties.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parties[0], month: parties[1], day: parties[2], hour: 12))
    }
}

/// L'onglet « Progrès » : une période pour tout l'écran (7 jours, 30 jours, 3 mois… ou une plage choisie), et ce que
/// le corps en dit — la tendance du poids, la composition, les mensurations.
struct EcranProgres: View {
    /// Le + de la barre d'onglets touché ici (un compteur) : « Mesure ou bilan » s'ouvre.
    var ajoutDemande = 0
    @Environment(Application.self) private var application
    @Environment(DiscussionHector.self) private var hector
    @State private var photos: PhotosOuvertes?
    @Environment(\.scenePhase) private var phase
    @Environment(\.ecranDeDemonstration) private var demonstration
    /// La période est gardée d'une ouverture à l'autre.
    @AppStorage("stats_periode") private var periodeGardee = "30"
    @State private var modele: ModeleProgres?
    @State private var poidsVise: SaisieRapide?
    @State private var mesures: MesuresOuvertes?
    @State private var peseesOuvertes = false
    /// « Mesure ou bilan » : la pesée, l'import de la balance, les mensurations, l'analyse d'Hector ; et ce qui la suit, une fois
    /// refermée.
    @State private var ajoutOuvert = false
    @State private var suite: (() -> Void)?
    @State private var programmeOuvert: ProgrammeOuvert?
    @State private var reglagesMuscu = false
    @State private var explication: MaintenanceOuverte?

    /// Un autre écran a demandé un onglet (« Ta semaine » ouvre Muscu) : on l'ouvre, puis on oublie la demande.
    private func ouvrirOngletDemande() {
        guard let demande = application.progresDemande, let modele, let onglet = ModeleProgres.Onglet(rawValue: demande) else { return }
        modele.onglet = onglet
        application.progresDemande = nil
    }

    /// « Mesure ou bilan » se referme, puis ce qu'on y a choisi s'ouvre (iOS n'ouvre rien tant qu'elle se referme).
    private func refermerLAjout(puis faire: @escaping () -> Void) {
        suite = faire
        ajoutOuvert = false
    }

    var body: some View {
        NavigationStack {
            Group {
                if let modele {
                    contenu(modele)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Ta progression")
            .toolbar(.hidden, for: .navigationBar)
        }
        .task {
            guard modele == nil else { return }
            // Pour les captures : toujours les 30 derniers jours, quel que soit le dernier choix.
            let ecran = ModeleProgres(application: application, periode: demonstration == nil ? periodeGardee : demonstration == "courbe-7j" ? "7" : "30")
            modele = ecran
            ouvrirOngletDemande()
            if ["corps", "compo", "mesures", "photos", "courbe-7j"].contains(demonstration ?? "") { ecran.onglet = .corps }
            if demonstration == "photos" { photos = PhotosOuvertes(modele: ModelePhotosProgression(application: application)) }
            if demonstration == "mesures" { mesures = MesuresOuvertes(ecran.mesures()) }
            if demonstration == "ajout-mesure" { ajoutOuvert = true }
            if demonstration == "pesees" { ecran.onglet = .corps; peseesOuvertes = true }
            if demonstration == "analyse-periode" { hector.analyser(application, periode: ecran) }
            if demonstration == "nutrition" || demonstration == "nutrition2" { ecran.onglet = .repas }
            if demonstration == "activite" || demonstration == "activite2" { ecran.onglet = .cardio }
            if ["muscu", "muscu2", "muscu3", "programme-progres", "reglages-zones"].contains(demonstration ?? "") { ecran.onglet = .muscu }
            if demonstration == "reglages-zones" { reglagesMuscu = true }
            if demonstration == "astuces-progres" { application.relancerAstuces(ouvrir: false) }
            if demonstration == "maintenance", let m = ecran.synthese?.maintenance { explication = MaintenanceOuverte(explication: m.explication) }
            if demonstration == "programme-progres", let p = ecran.muscu?.programmes.first, let d = ecran.detailDernierePassage(p) { programmeOuvert = ProgrammeOuvert(programme: p, derniere: d) }
        }
        .onChange(of: application.version) { _, _ in modele?.rafraichir() }
        .onChange(of: phase) { _, nouvelle in
            if nouvelle == .active { modele?.rafraichir() }
        }
        .onChange(of: application.progresDemande) { _, _ in ouvrirOngletDemande() }
        .onAppear { ouvrirOngletDemande() }
        .auPlusDeLaBarre(ajoutDemande, pret: modele != nil) { ajoutOuvert = true }
    }

    @ViewBuilder
    private func contenu(_ modele: ModeleProgres) -> some View {
        ScrollViewReader { defilement in
            liste(modele)
                .task {
                    // Pour les captures : la suite de l'onglet (composition, mensurations ; répartition, aliments ; records, pas).
                    guard let suite = ["resume2": "suite-resume", "regularite": "regularite", "compo": "suite-corps","nutrition2": "suite-repas", "activite2": "suite-cardio", "muscu2": "suite-zones", "muscu3": "suite-muscu"][demonstration ?? ""] else { return }
                    try? await Task.sleep(for: .milliseconds(700))
                    defilement.scrollTo(suite, anchor: .top)
                }
        }
    }

    private func liste(_ modele: ModeleProgres) -> some View {
        List {
            // L'astuce de l'écran : les onglets et la période.
            SectionAstuce(affichee: application.astuce(ecran: "stats", presentes: ["stats-onglets"]), id: "stats-onglets")
            Section {
                if case .perso = modele.periode {
                    PlageChoisie(modele: modele, aujourdHui: application.aujourdHui())
                }
                Pastilles(choix: ModeleProgres.Onglet.allCases.map { ($0, $0.nom) },
                          selection: Binding(get: { modele.onglet }, set: { modele.onglet = $0 }), libelle: "Catégorie de Progrès")
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            switch modele.onglet {
            case .resume:
                if let synthese = modele.synthese {
                    SectionsResume(resume: synthese, agir: { action in
                        poidsVise = action == .poidsVise ? modele.saisiePoidsVise() : modele.saisiePoids()
                    }, ouvrir: { onglet in
                        modele.onglet = ["poids": .corps, "nutrition": .repas, "activite": .cardio, "muscu": .muscu][onglet] ?? .resume
                    }, expliquer: { explication = MaintenanceOuverte(explication: $0) })
                }
            case .corps:
                if let corps = modele.corps {
                    SectionsCorps(corps: corps) {
                        poidsVise = modele.saisiePoidsVise()
                    } mesurer: {
                        mesures = MesuresOuvertes(modele.mesures())
                    } peser: {
                        peseesOuvertes = true
                    }
                    SectionPhotosProgression { photos = PhotosOuvertes(modele: ModelePhotosProgression(application: application)) }
                }
            case .repas:
                if let repas = modele.repas {
                    SectionsRepas(repas: repas)
                }
            case .cardio:
                if let cardio = modele.cardio {
                    SectionsProgresCardio(cardio: cardio) { modele.choisir(sport: $0) }
                }
            case .muscu:
                if let muscu = modele.muscu {
                    SectionsProgresMuscu(muscu: muscu, zones: modele.zones, choisir: { modele.choisir(exercice: $0) }, ouvrirProgramme: { p in
                        if let d = modele.detailDernierePassage(p) { programmeOuvert = ProgrammeOuvert(programme: p, derniere: d) }
                    }, zonesPersonnalisees: application.depot?.coffre.profil["zonesPerso"] != nil, reglerZones: { reglagesMuscu = true })
                }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(EcartOnglet.cartes)
        .contentMargins(.top, 6, for: .scrollContent)
        .fondOlive()
        // La période, ses jours et à quoi elle est comparée : toujours là, même au bas de la page.
        .rangeeDuHaut {
            Menu {
                Picker("Période", selection: Binding(get: { modele.periode.cle }, set: { cle in choisir(cle, modele) })) {
                    ForEach(PeriodeProgres.proposees, id: \.cle) { periode in
                        Text(periode.libelle).tag(periode.cle)
                    }
                    Text("Perso").tag("perso")
                }
            } label: {
                HStack(spacing: 5) {
                    Text(modele.periode.libelle)
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .heavy))
                }
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(Theme.carte, in: Capsule())
                .background(Capsule().fill(Theme.ombreCarte).offset(y: 3))
                .fixedSize()
                .toucherLarge(2)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Période analysée : \(modele.periode.libelle)")
            VStack(alignment: .leading, spacing: 1) {
                Text(modele.plage).font(.system(size: 13.5, weight: .bold, design: .rounded)).foregroundStyle(Theme.encre)
                Text(modele.comparaison).font(.system(size: 12)).foregroundStyle(Theme.gris)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .accessibilityElement(children: .combine)
        }
        .sheet(item: $poidsVise) { saisie in
            FeuilleSaisieRapide(saisie: saisie) { saisie, verifie in modele.valider(saisie, verifie: verifie) }
        }
        .sheet(item: $mesures) { ouvertes in
            FeuilleMesures(saisie: ouvertes.saisie, mensurationsDabord: ouvertes.mensurationsDabord) { modele.enregistrer($0, verifie: $1) }
        }
        .sheet(isPresented: $ajoutOuvert, onDismiss: {
            suite?()
            suite = nil
        }) {
            FeuilleAjoutMesure {
                refermerLAjout { poidsVise = modele.saisiePoids() }
            } mesurer: {
                refermerLAjout { mesures = MesuresOuvertes(modele.mesures(), mensurationsDabord: true) }
            } analyser: {
                refermerLAjout { hector.analyser(application, periode: modele) }
            }
        }
        .sheet(isPresented: $peseesOuvertes) { FeuillePesees() }
        .sheet(item: $photos) { ouvertes in
            FeuillePhotos(modele: ouvertes.modele)
        }
        .sheet(item: $programmeOuvert) { ouvert in
            FeuilleProgrammeProgres(ouvert: ouvert)
        }
        .sheet(isPresented: $reglagesMuscu) { FeuilleReglagesMuscu(page: .zones) }
        .sheet(item: $explication) { o in FeuilleMaintenance(explication: o.explication) }
    }

    private func choisir(_ cle: String, _ modele: ModeleProgres) {
        periodeGardee = cle
        if cle == "perso" { modele.choisirPerso() } else { modele.choisir(PeriodeProgres(cle: cle)) }
    }
}

/// Une plage choisie à la main : du … au …, parmi les 365 derniers jours.
struct PlageChoisie: View {
    let modele: ModeleProgres
    let aujourdHui: String

    var body: some View {
        let premier = JourCivil.date(modele.premierJour) ?? Date.distantPast, dernier = JourCivil.date(aujourdHui) ?? Date()
        DatePicker("Du", selection: Binding(get: { JourCivil.date(modele.debut) ?? dernier }, set: { modele.regler(debut: Jours.jour($0)) }), in: premier...dernier, displayedComponents: .date)
        DatePicker("au", selection: Binding(get: { JourCivil.date(modele.fin) ?? dernier }, set: { modele.regler(fin: Jours.jour($0)) }), in: premier...dernier, displayedComponents: .date)
        Text(modele.duree)
            .font(.footnote)
            .foregroundStyle(Theme.gris)
    }
}

/// Progrès › Corps.
struct SectionsCorps: View {
    let corps: ProgresCorps
    let viser: () -> Void
    let mesurer: () -> Void
    /// Ouvre la liste de toutes les pesées ; `nil` : rien à ouvrir (les données d'un autre compte).
    var peser: (() -> Void)?

    var body: some View {
        Section {
            if let vide = corps.vide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(Theme.gris)
            } else {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(corps.cles) { cle in
                        TuileCle(cle: cle)
                    }
                }
                .memeHauteur()
                .ligneDeCartes()
            }
        }
        Section(ProgresCorps.titreCourbe) {
            if !corps.sansGraphique {
                CourbeJours(etiquettes: corps.etiquettes, ligne: corps.tendance, points: corps.pesees, nomLigne: "Tendance", nomPoints: "Pesée", unite: "kg", couleur: Theme.olive)
                    .frame(height: 220)
                    .padding(.vertical, 4)
                    .accessibilityLabel("Courbe de poids : les pesées et leur tendance")
            }
            Text(corps.note)
                .font(.footnote)
                .foregroundStyle(Theme.gris)
                .id("suite-corps")
            if let action = corps.actionProjection {
                VStack(alignment: .leading, spacing: 6) {
                    if !corps.projection.isEmpty {
                        Text(corps.projection).font(.subheadline.weight(.medium))
                    }
                    Button(action: viser) {
                        Text(corps.suiteProjection.isEmpty ? action : action + " " + corps.suiteProjection)
                            .font(.subheadline)
                            .multilineTextAlignment(.leading)
                    }
                }
                .padding(.vertical, 2)
            }
            if let peser {
                Button(action: peser) { LigneVers(symbole: "scalemass.fill", titre: "Toutes tes pesées", precision: "Les voir, en corriger une, en effacer une") }
            }
        }
        Section(ProgresCorps.titreCompo) {
            if !corps.sansCompo {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(Array(corps.compo.enumerated()), id: \.offset) { rang, compo in
                        CaseCompo(compo: compo, etiquettes: corps.etiquettes, couleur: rang == 0 ? Theme.brun : Theme.olive)
                    }
                }
                .padding(.vertical, 4)
            }
            Text(corps.noteCompo)
                .font(.footnote)
                .foregroundStyle(Theme.gris)
        }
        Section {
            if let vide = corps.mensurationsVide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(Theme.gris)
            }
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
                            .foregroundStyle(mesure.sens == "bon" ? Theme.oliveTexte : mesure.sens == "mauvais" ? Theme.alerte : Theme.gris)
                            .frame(minWidth: 62, alignment: .trailing)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Button(action: mesurer) {
                Label(corps.mensurations.isEmpty ? "Ajouter des mesures" : "Noter mes mesures du jour", systemImage: "plus")
            }
        } header: {
            Text(ProgresCorps.titreMensurations)
        } footer: {
            if !corps.mensurations.isEmpty { Text(ProgresCorps.legendeMensurations) }
        }
    }
}

/// Un chiffre clé : son nom, sa valeur (en couleur quand elle se juge), son évolution face à la période d'avant, ce
/// qu'il faut en penser.
struct TuileCle: View {
    let titre: String
    let valeur: String
    let ton: ProgresCorps.Ton
    let sous: String
    var evolution: ProgresRepas.Evolution?

    init(cle: ProgresCorps.Cle) {
        self.init(titre: cle.titre, valeur: cle.valeur, ton: cle.ton, sous: cle.sous)
    }

    init(cle: ProgresRepas.Cle) {
        // Deux morceaux dans une tuile étroite : un par ligne, sans « · » au bout.
        self.init(titre: cle.titre, valeur: cle.valeur, ton: cle.ton, sous: cle.large ? cle.sous : cle.sous.replacingOccurrences(of: " · ", with: "\n"), evolution: cle.evolution)
    }

    init(titre: String, valeur: String, ton: ProgresCorps.Ton, sous: String, evolution: ProgresRepas.Evolution? = nil) {
        self.titre = titre
        self.valeur = valeur
        self.ton = ton
        self.sous = sous
        self.evolution = evolution
    }

    private var couleur: Color {
        switch ton {
        case .bon: return Theme.oliveTexte
        case .attention: return Theme.attention
        case .mauvais: return Theme.alerte
        case .neutre: return Theme.encre
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titre)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.gris)
            Text(valeur)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(couleur)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let evolution {
                Text(evolution.texte)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(evolution.sens == "hausse" ? Theme.oliveTexte : evolution.sens == "baisse" ? Theme.alerte : Theme.gris)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !sous.isEmpty {
                Text(sous)
                    .font(.caption)
                    .foregroundStyle(Theme.gris)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 92, maxHeight: .infinity, alignment: .topLeading)
        .padding(14)
        .carteOlive(18)
        .accessibilityElement(children: .combine)
    }
}

/// Une mesure de la composition : sa dernière valeur, son écart, sa petite courbe.
struct CaseCompo: View {
    let compo: ProgresCorps.Compo
    let etiquettes: [String]
    let couleur: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(compo.nom)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.gris)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(compo.texte)
                    .font(.headline)
                    .monospacedDigit()
                if let ecart = compo.ecart {
                    Text(ecart)
                        .font(.caption)
                        .foregroundStyle(Theme.gris)
                        .monospacedDigit()
                }
            }
            if !compo.vide {
                CourbeJours(etiquettes: etiquettes, ligne: compo.valeurs, points: compo.valeurs, nomLigne: compo.nom, nomPoints: compo.nom, unite: "%", couleur: couleur, compacte: true)
                    .frame(height: 96)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }
}

/// Une courbe jour par jour : une ligne (qui passe par-dessus les jours sans valeur) et des points. Un toucher montre le
/// jour le plus proche (sa date, la ligne et le point) et le garde affiché ; toucher le même jour le cache.
struct CourbeJours: View {
    let etiquettes: [String]
    let ligne: [Double?]
    let points: [Double?]
    let nomLigne: String
    let nomPoints: String
    let unite: String
    let couleur: Color
    var compacte = false
    @Environment(\.ecranDeDemonstration) private var demonstration
    /// L'endroit touché, compté en jours.
    @State private var touche: Double?

    private var choisi: Int? {
        guard let touche else { return nil }
        let rang = Int(touche.rounded())
        return etiquettes.indices.contains(rang) ? rang : nil
    }

    /// L'étendue de l'axe : les valeurs, avec un peu d'air — jamais depuis zéro (2 kg de moins ne se verraient pas).
    private var etendue: ClosedRange<Double> {
        let valeurs = (ligne + points).compactMap { $0 }.filter { $0.isFinite }
        guard let bas = valeurs.min(), let haut = valeurs.max() else { return 0...1 }
        let marge = max((haut - bas) * 0.12, 0.3)
        return (bas - marge)...(haut + marge)
    }

    /// Les jours dont la date s'écrit sous l'axe : cinq au plus (trois sur une petite courbe), sans qu'elles se touchent.
    private var reperes: [Double] {
        AxeCourbe.reperes(etiquettes.count, auPlus: compacte ? 3 : 5).map(Double.init)
    }

    private func ecrit(_ v: Double) -> String { JSONValeur.nombreFr(v, decimales: 1) + " " + unite }

    var body: some View {
        Chart {
            ForEach(Array(ligne.enumerated()), id: \.offset) { rang, valeur in
                if let valeur, valeur.isFinite {
                    AreaMark(x: .value("Jour", Double(rang)), yStart: .value(nomLigne, etendue.lowerBound), yEnd: .value(nomLigne, valeur))
                        .foregroundStyle(LinearGradient(colors: [couleur.opacity(compacte ? 0.16 : 0.22), couleur.opacity(0)], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Jour", Double(rang)), y: .value(nomLigne, valeur), series: .value("Série", nomLigne))
                        .foregroundStyle(couleur)
                        .lineStyle(StrokeStyle(lineWidth: compacte ? 2 : 2.5, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.monotone)
                }
            }
            ForEach(Array(points.enumerated()), id: \.offset) { rang, valeur in
                if let valeur, valeur.isFinite {
                    PointMark(x: .value("Jour", Double(rang)), y: .value(nomPoints, valeur))
                        .foregroundStyle(compacte ? couleur : couleur.opacity(0.55))
                        .symbolSize(compacte ? 18 : 30)
                }
            }
            if let choisi {
                RuleMark(x: .value("Jour", Double(choisi)))
                    .foregroundStyle(Theme.gris.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(position: .overlay, alignment: .top, spacing: 0, overflowResolution: .init(x: .fit(to: .plot), y: .fit(to: .plot))) {
                        bulle(choisi).fixedSize()
                    }
                // Le jour touché, marqué sur la ligne.
                if ligne.indices.contains(choisi), let v = ligne[choisi], v.isFinite {
                    PointMark(x: .value("Jour", Double(choisi)), y: .value(nomLigne, v))
                        .foregroundStyle(couleur)
                        .symbolSize(compacte ? 50 : 80)
                }
            }
        }
        .chartXScale(domain: -0.3...(Double(max(etiquettes.count - 1, 1)) + 0.3))
        .chartYScale(domain: etendue)
        .chartXAxis {
            AxisMarks(values: reperes) { valeur in
                // La première date part du bord gauche, la dernière finit au bord droit : aucune ne déborde.
                let rang = Int((valeur.as(Double.self) ?? 0).rounded())
                AxisValueLabel(anchor: rang == 0 ? .topLeading : rang >= etiquettes.count - 1 ? .topTrailing : .top) {
                    if etiquettes.indices.contains(rang) {
                        Text(etiquettes[rang]).font(.caption2)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: compacte ? 3 : 5)) { valeur in
                AxisGridLine()
                AxisValueLabel {
                    if let v = valeur.as(Double.self) {
                        Text(JSONValeur.nombreFr(v, decimales: 1)).font(.caption2).monospacedDigit()
                    }
                }
            }
        }
        .chartLegend(.hidden)
        .toucherUnJour($touche, nombre: etiquettes.count)
        .onChange(of: etiquettes) { _, _ in touche = nil }
        .task {
            // Pour les captures : l'avant-dernier jour touché.
            if demonstration == "courbe-7j", !compacte, touche == nil { touche = Double(max(etiquettes.count - 2, 0)) }
        }
    }

    /// Ce que valent la ligne et le point au jour touché : la date, puis chaque valeur avec la pastille de sa série.
    private func bulle(_ rang: Int) -> some View {
        let l = compacte ? nil : ligne.indices.contains(rang) ? ligne[rang] : nil
        let p = points.indices.contains(rang) ? points[rang] : nil
        return VStack(alignment: .leading, spacing: 4) {
            Text(etiquettes[rang]).font(.caption.weight(.bold)).foregroundStyle(Theme.encre)
            if let l { valeur(nomLigne, ecrit(l), pastille: couleur) }
            if let p { valeur(nomPoints, ecrit(p), pastille: couleur.opacity(0.55)) }
            if l == nil && p == nil { Text("Pas de valeur ce jour-là").font(.caption2).foregroundStyle(Theme.gris) }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .carteOlive(12)
        .shadow(color: Color.black.opacity(0.14), radius: 6, y: 2)
        .accessibilityElement(children: .combine)
    }

    private func valeur(_ nom: String, _ texte: String, pastille: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(pastille).frame(width: 8, height: 8)
            (Text("\(nom) : ").foregroundStyle(Theme.gris) + Text(texte).fontWeight(.semibold).foregroundStyle(Theme.encre))
                .font(.caption2)
                .monospacedDigit()
        }
    }
}

/// Le + de la barre, dans Progrès : se peser, importer les pesées de la balance Withings, noter ses mensurations, ou demander à
/// Hector d'analyser la période (dans sa conversation). L'import se fait ici, et dit ce qu'il a trouvé ; le reste s'ouvre une fois cette feuille refermée.
struct FeuilleAjoutMesure: View {
    let peser: () -> Void
    let mesurer: () -> Void
    let analyser: () -> Void
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @State private var importEnCours = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            List {
                Section("Une nouvelle mesure") {
                    Button(action: peser) {
                        LibelleReglage(symbole: "scalemass.fill", titre: "Pesée", precision: "Ton poids du jour, idéalement le matin à jeun")
                    }
                    if application.withingsVisible {
                        Button(action: importer) {
                            HStack(spacing: 8) {
                                LibelleReglage(symbole: "square.and.arrow.down.fill", titre: "Importer de Withings",
                                               precision: application.withingsConnecte ? "Les pesées des 90 derniers jours de ta balance" : "Ta balance n'est pas encore reliée")
                                Spacer(minLength: 8)
                                if importEnCours { ProgressView() }
                            }
                        }
                        .disabled(importEnCours)
                    }
                    Button(action: mesurer) {
                        LibelleReglage(symbole: "ruler.fill", titre: "Mensurations", precision: "Taille, bras, cuisses… au mètre ruban")
                    }
                }
                if application.iaPourTexte {
                    Section("Un bilan avec Hector") {
                        Button(action: analyser) {
                            LibelleReglage(symbole: "bubble.left.and.bubble.right.fill", titre: "Analyser ma période", precision: "Tes repas, ton poids et tes séances ; vous en parlez ensuite")
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Mesure ou bilan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { fermer() } } }
            .alert("Balance Withings", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                // Ce qui vient d'arriver se lit dans Progrès.
                Button("OK", role: .cancel) { fermer() }
            } message: {
                Text(message ?? "")
            }
        }
        .presentationDetents([.fraction(0.64), .large])
    }

    private func importer() {
        guard application.withingsConnecte else {
            message = "Relie ta balance une fois depuis le site (Réglages › Balance Withings) : elle se synchronise ensuite ici."
            return
        }
        importEnCours = true
        Task {
            message = await application.importerMaintenantWithings()
            importEnCours = false
        }
    }
}

/// La fenêtre « Mesures » à ouvrir, les mensurations en premier quand c'est elles qu'on vient noter.
struct MesuresOuvertes: Identifiable {
    let saisie: SaisieMesures
    let mensurationsDabord: Bool
    var id: String { saisie.id }

    init?(_ saisie: SaisieMesures?, mensurationsDabord: Bool = false) {
        guard let saisie else { return nil }
        self.saisie = saisie
        self.mensurationsDabord = mensurationsDabord
    }
}

/// La fenêtre « Mesures » : le poids, la composition du corps (ce que donne une balance à impédance), les
/// mensurations au mètre ruban. Un champ laissé vide n'est pas noté.
struct FeuilleMesures: View {
    @State var saisie: SaisieMesures
    var mensurationsDabord = false
    /// Enregistre les mesures (le second paramètre : elles viennent d'être confirmées) et dit ce qu'elles sont devenues.
    let valider: (SaisieMesures, Bool) -> Depot.SuiteSaisie
    @State private var depart: SaisieMesures?
    @State private var question: String?
    @State private var refus: String?
    @Environment(\.dismiss) private var fermer
    @FocusState private var champ: String?

    var body: some View {
        NavigationStack {
            Form {
                if mensurationsDabord { mensurations }
                Section(saisie.date) {
                    ligne("Poids total", unite: "kg", cle: "poids", texte: $saisie.poids, exemple: "70")
                }
                Section {
                    ForEach(SaisieMesures.composition) { c in
                        ligne(c.nom, unite: c.unite, cle: c.cle, texte: valeur(c.cle), exemple: "—")
                    }
                } header: {
                    Text("Composition (corps entier)")
                } footer: {
                    Text(SaisieMesures.noteComposition)
                }
                if !mensurationsDabord { mensurations }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Mesures")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { BoutonAnnuler() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Enregistrer") {
                        champ = nil
                        enregistrer(verifie: false)
                    }
                    .fontWeight(.semibold)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { champ = nil }.fontWeight(.semibold)
                }
            }
            .alert("Tu confirmes ?", isPresented: Binding(get: { question != nil }, set: { _ in })) {
                Button("Garder") {
                    question = nil
                    enregistrer(verifie: true)
                }
                Button("Corriger", role: .cancel) { question = nil }
            } message: {
                Text(question ?? "")
            }
            .alert("Valeur impossible", isPresented: Binding(get: { refus != nil }, set: { _ in })) {
                Button("Corriger", role: .cancel) { refus = nil }
            } message: {
                Text(refus ?? "")
            }
        }
        .onAppear { if depart == nil { depart = saisie } }
        .gardeLaSaisie(depart.map { $0 != saisie } ?? false)
    }

    private func enregistrer(verifie: Bool) {
        switch valider(saisie, verifie) {
        case .faite, .invalide: fermer()
        case .refus(let texte): refus = texte
        case .question(let texte): question = texte
        }
    }

    private var mensurations: some View {
        Section {
            ForEach(SaisieMesures.mensurations) { c in
                ligne(c.nom, unite: c.unite, cle: c.cle, texte: valeur(c.cle), exemple: "—")
            }
        } header: {
            Text("Mensurations")
        } footer: {
            Text(SaisieMesures.noteMensurations)
        }
    }

    private func valeur(_ cle: String) -> Binding<String> {
        Binding(get: { saisie.champs[cle] ?? "" }, set: { saisie.champs[cle] = $0 })
    }

    private func ligne(_ nom: String, unite: String, cle: String, texte: Binding<String>, exemple: String) -> some View {
        LabeledContent(nom) {
            HStack(spacing: 6) {
                TextField(exemple, text: texte)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .focused($champ, equals: cle)
                Text(unite)
                    .foregroundStyle(Theme.gris)
                    .frame(minWidth: 26, alignment: .leading)
            }
        }
    }
}

/// Progrès › Repas.
struct SectionsRepas: View {
    let repas: ProgresRepas
    @State private var courbe = "kcal"

    private static func couleur(_ cle: String) -> Color {
        switch cle {
        case "p": return Theme.proteines
        case "c": return Theme.glucides
        case "f": return Theme.lipides
        case "eau": return Theme.eau
        default: return Theme.olive
        }
    }

    var body: some View {
        Section {
            if let vide = repas.vide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(Theme.gris)
            } else {
                // Deux par ligne ; « Jours notés » prend toute la largeur.
                VStack(spacing: 12) {
                    let etroites = repas.cles.filter { !$0.large }
                    ForEach(Array(stride(from: 0, to: etroites.count, by: 2)), id: \.self) { rang in
                        HStack(alignment: .top, spacing: 12) {
                            TuileCle(cle: etroites[rang])
                            if rang + 1 < etroites.count {
                                TuileCle(cle: etroites[rang + 1])
                            } else {
                                Color.clear.frame(maxWidth: .infinity)
                            }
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
        Section {
            Picker("Courbe affichée", selection: $courbe) {
                ForEach(repas.courbes) { c in
                    // « Calories » ne tenait pas sur un petit iPhone.
                    Text(c.cle == "kcal" ? "kcal" : c.onglet).tag(c.cle)
                }
            }
            .pickerStyle(.segmented)
            if let c = repas.courbes.first(where: { $0.cle == courbe }) {
                CourbeObjectif(etiquettes: repas.etiquettes, valeurs: c.valeurs, objectifs: c.objectifs, weekEnds: repas.weekEnds, nom: c.nom, unite: c.unite, couleur: Self.couleur(c.cle))
                    .frame(height: 220)
                    .padding(.vertical, 4)
                    .accessibilityLabel("\(c.nom) : chaque jour de la période, face à l'objectif")
            }
            Text(ProgresRepas.legende)
                .font(.footnote)
                .foregroundStyle(Theme.gris)
                .id("suite-repas")
        }
        Section(ProgresRepas.titreRepartition) {
            if let vide = repas.repartitionVide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(Theme.gris)
            } else {
                BarreRepartition(parts: repas.repartition.map { (couleur: Self.couleur($0.cle), poids: $0.kcal) })
                    .frame(height: 14)
                    .padding(.vertical, 4)
                    .accessibilityLabel(repas.repartition.map(\.court).joined(separator: ", "))
                ForEach(repas.repartition) { part in
                    HStack(spacing: 8) {
                        Circle().fill(Self.couleur(part.cle)).frame(width: 10, height: 10)
                        Text(part.texte).font(.subheadline).monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        Section(ProgresRepas.titreAliments) {
            if let vide = repas.alimentsVide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(Theme.gris)
            }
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

/// Une barre partagée entre plusieurs parts, chacune large selon ce qu'elle pèse.
struct BarreRepartition: View {
    let parts: [(couleur: Color, poids: Double)]

    var body: some View {
        GeometryReader { g in
            let total = max(parts.reduce(0) { $0 + max(0, $1.poids) }, 0.0001), espace = CGFloat(max(parts.count - 1, 0)) * 2
            HStack(spacing: 2) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(part.couleur)
                        .frame(width: max(0, (g.size.width - espace) * CGFloat(max(0, part.poids) / total)))
                }
            }
        }
    }
}

/// Une courbe jour par jour face à son objectif : ce qui a été fait en aire pleine (coupée aux jours sans rien de
/// noté), l'objectif de chaque jour en pointillés, les week-ends grisés. Toucher la courbe montre un jour.
struct CourbeObjectif: View {
    let etiquettes: [String]
    let valeurs: [Double?]
    let objectifs: [Double?]
    let weekEnds: [Bool]
    let nom: String
    let unite: String
    let couleur: Color
    @State private var touche: Double?

    /// Un tronçon : des jours qui se suivent, tous renseignés.
    private struct Troncon: Identifiable {
        let id: Int
        let points: [(rang: Int, valeur: Double)]
    }

    private static func troncons(_ serie: [Double?]) -> [Troncon] {
        var liste: [Troncon] = [], enCours: [(rang: Int, valeur: Double)] = []
        for (rang, valeur) in serie.enumerated() {
            if let valeur, valeur.isFinite {
                enCours.append((rang, valeur))
            } else if !enCours.isEmpty {
                liste.append(Troncon(id: liste.count, points: enCours))
                enCours = []
            }
        }
        if !enCours.isEmpty { liste.append(Troncon(id: liste.count, points: enCours)) }
        return liste
    }

    private var choisi: Int? {
        guard let touche else { return nil }
        let rang = Int(touche.rounded())
        return etiquettes.indices.contains(rang) ? rang : nil
    }

    private var plafond: Double {
        let haut = (valeurs + objectifs).compactMap { $0 }.filter { $0.isFinite }.max() ?? 0
        return max(haut * 1.1, 1)
    }

    private var reperes: [Double] {
        AxeCourbe.reperes(etiquettes.count, auPlus: 5).map(Double.init)
    }

    private func ecrit(_ v: Double) -> String { JSONValeur.nombreFr(v, decimales: 0) + (unite.isEmpty ? "" : " " + unite) }

    var body: some View {
        Chart {
            ForEach(Array(weekEnds.enumerated()), id: \.offset) { rang, weekEnd in
                if weekEnd {
                    RectangleMark(xStart: .value("Jour", Double(rang) - 0.5), xEnd: .value("Jour", Double(rang) + 0.5))
                        .foregroundStyle(Theme.creux)
                }
            }
            ForEach(Self.troncons(valeurs)) { troncon in
                ForEach(troncon.points, id: \.rang) { point in
                    AreaMark(x: .value("Jour", Double(point.rang)), y: .value(nom, point.valeur), series: .value("Série", "aire-\(troncon.id)"), stacking: .unstacked)
                        .foregroundStyle(LinearGradient(colors: [couleur.opacity(0.28), couleur.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Jour", Double(point.rang)), y: .value(nom, point.valeur), series: .value("Série", "ligne-\(troncon.id)"))
                        .foregroundStyle(couleur)
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.monotone)
                    // Un jour isolé ne fait pas une ligne : un point.
                    if troncon.points.count == 1 {
                        PointMark(x: .value("Jour", Double(point.rang)), y: .value(nom, point.valeur))
                            .foregroundStyle(couleur)
                            .symbolSize(26)
                    }
                }
            }
            ForEach(Self.troncons(objectifs)) { troncon in
                ForEach(troncon.points, id: \.rang) { point in
                    LineMark(x: .value("Jour", Double(point.rang)), y: .value("Objectif", point.valeur), series: .value("Série", "objectif-\(troncon.id)"))
                        .foregroundStyle(Theme.gris)
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 5]))
                        .interpolationMethod(.monotone)
                }
            }
            if let choisi {
                RuleMark(x: .value("Jour", Double(choisi)))
                    .foregroundStyle(Theme.gris.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(position: .overlay, alignment: .top, spacing: 0, overflowResolution: .init(x: .fit(to: .plot), y: .fit(to: .plot))) {
                        bulle(choisi).fixedSize()
                    }
            }
        }
        .chartXScale(domain: -0.5...(Double(max(etiquettes.count - 1, 1)) + 0.5))
        .chartYScale(domain: 0...plafond)
        .chartXAxis {
            AxisMarks(values: reperes) { valeur in
                let rang = Int((valeur.as(Double.self) ?? 0).rounded())
                AxisValueLabel(anchor: rang == 0 ? .topLeading : rang >= etiquettes.count - 1 ? .topTrailing : .top) {
                    if etiquettes.indices.contains(rang) {
                        Text(etiquettes[rang]).font(.caption2)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 5)) { valeur in
                AxisGridLine()
                AxisValueLabel {
                    if let v = valeur.as(Double.self) {
                        Text(JSONValeur.nombreFr(v, decimales: 0)).font(.caption2).monospacedDigit()
                    }
                }
            }
        }
        .chartLegend(.hidden)
        .toucherUnJour($touche, nombre: etiquettes.count)
        .onChange(of: etiquettes) { _, _ in touche = nil }
    }

    private func bulle(_ rang: Int) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(etiquettes[rang]).font(.caption2.weight(.semibold)).foregroundStyle(Theme.gris)
            if let v = valeurs.indices.contains(rang) ? valeurs[rang] : nil {
                Text("\(nom) : \(ecrit(v))").font(.caption2.weight(.semibold)).monospacedDigit()
            } else {
                Text("Rien de noté").font(.caption2)
            }
            if let v = objectifs.indices.contains(rang) ? objectifs[rang] : nil {
                Text("Objectif : \(ecrit(v))").font(.caption2).monospacedDigit()
            }
        }
        .padding(8)
        .carteOlive(10)
        .shadow(color: Color.black.opacity(0.12), radius: 6, y: 2)
    }
}
