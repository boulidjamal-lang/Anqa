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
    @Environment(Application.self) private var application
    @Environment(\.scenePhase) private var phase
    @Environment(\.ecranDeDemonstration) private var demonstration
    /// La période est gardée d'une ouverture à l'autre.
    @AppStorage("stats_periode") private var periodeGardee = "30"
    @State private var modele: ModeleProgres?
    @State private var poidsVise: SaisieRapide?
    @State private var mesures: SaisieMesures?

    var body: some View {
        NavigationStack {
            Group {
                if let modele {
                    contenu(modele)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Progrès")
        }
        .task {
            guard modele == nil else { return }
            // Pour les captures : toujours les 30 derniers jours, quel que soit le dernier choix.
            let ecran = ModeleProgres(application: application, periode: demonstration == nil ? periodeGardee : "30")
            modele = ecran
            if demonstration == "mesures" { mesures = ecran.mesures() }
        }
        .onChange(of: application.version) { _, _ in modele?.rafraichir() }
        .onChange(of: phase) { _, nouvelle in
            if nouvelle == .active { modele?.rafraichir() }
        }
    }

    @ViewBuilder
    private func contenu(_ modele: ModeleProgres) -> some View {
        ScrollViewReader { defilement in
            liste(modele)
                .task {
                    // Pour les captures : la suite de l'onglet (composition, mensurations).
                    guard demonstration == "compo" else { return }
                    try? await Task.sleep(for: .milliseconds(700))
                    defilement.scrollTo("suite-corps", anchor: .top)
                }
        }
    }

    private func liste(_ modele: ModeleProgres) -> some View {
        List {
            Section {
                Text(modele.resume)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
                    .listRowBackground(Color.clear)
                if case .perso = modele.periode {
                    PlageChoisie(modele: modele, aujourdHui: application.aujourdHui())
                }
            }
            if let corps = modele.corps {
                SectionsCorps(corps: corps) {
                    poidsVise = modele.saisiePoidsVise()
                } mesurer: {
                    mesures = modele.mesures()
                }
            }
        }
        .listStyle(.insetGrouped)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Période", selection: Binding(get: { modele.periode.cle }, set: { cle in choisir(cle, modele) })) {
                        ForEach(PeriodeProgres.proposees, id: \.cle) { periode in
                            Text(periode.libelle).tag(periode.cle)
                        }
                        Text("Perso").tag("perso")
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(modele.periode.libelle)
                        Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold))
                }
                .accessibilityLabel("Période analysée : \(modele.periode.libelle)")
            }
        }
        .sheet(item: $poidsVise) { saisie in
            FeuilleSaisieRapide(saisie: saisie) { saisie, verifie in modele.valider(saisie, verifie: verifie) }
        }
        .sheet(item: $mesures) { saisie in
            FeuilleMesures(saisie: saisie) { modele.enregistrer($0) }
        }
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
            .foregroundStyle(.secondary)
    }
}

/// Progrès › Corps.
struct SectionsCorps: View {
    let corps: ProgresCorps
    let viser: () -> Void
    let mesurer: () -> Void

    var body: some View {
        Section {
            if let vide = corps.vide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(corps.cles) { cle in
                        TuileCle(cle: cle)
                    }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
        }
        Section(ProgresCorps.titreCourbe) {
            if !corps.sansGraphique {
                CourbeJours(etiquettes: corps.etiquettes, ligne: corps.tendance, points: corps.pesees, nomLigne: "Tendance 7 j", nomPoints: "Pesée", unite: "kg", couleur: Color.primary)
                    .frame(height: 220)
                    .padding(.vertical, 4)
                    .accessibilityLabel("Courbe de poids : les pesées et leur moyenne sur 7 jours")
            }
            Text(corps.note)
                .font(.footnote)
                .foregroundStyle(.secondary)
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
        }
        Section(ProgresCorps.titreCompo) {
            if !corps.sansCompo {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(Array(corps.compo.enumerated()), id: \.offset) { rang, compo in
                        CaseCompo(compo: compo, etiquettes: corps.etiquettes, couleur: rang == 0 ? Theme.lipides : Theme.accent)
                    }
                }
                .padding(.vertical, 4)
            }
            Text(corps.noteCompo)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        Section {
            if let vide = corps.mensurationsVide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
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
                            .foregroundStyle(mesure.sens == "bon" ? Theme.accent : mesure.sens == "mauvais" ? Theme.alerte : Color.secondary)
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

/// Un chiffre clé : son nom, sa valeur (en couleur quand elle se juge), ce qu'il faut en penser.
struct TuileCle: View {
    let cle: ProgresCorps.Cle

    private var couleur: Color {
        switch cle.ton {
        case .bon: return Theme.accent
        case .attention: return Theme.glucides
        case .mauvais: return Theme.alerte
        case .neutre: return Color.primary
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(cle.titre)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(cle.valeur)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(couleur)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if !cle.sous.isEmpty {
                Text(cle.sous)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .padding(14)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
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
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(compo.texte)
                    .font(.headline)
                    .monospacedDigit()
                if let ecart = compo.ecart {
                    Text(ecart)
                        .font(.caption)
                        .foregroundStyle(.secondary)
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

/// Une courbe jour par jour : une ligne (qui passe par-dessus les jours sans valeur) et des points. Toucher la courbe
/// montre un jour.
struct CourbeJours: View {
    let etiquettes: [String]
    let ligne: [Double?]
    let points: [Double?]
    let nomLigne: String
    let nomPoints: String
    let unite: String
    let couleur: Color
    var compacte = false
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

    /// Les jours dont la date s'écrit sous l'axe : cinq au plus (trois sur une petite courbe), répartis.
    private var reperes: [Double] {
        let n = etiquettes.count, nombre = compacte ? 3 : 5
        guard n > nombre else { return (0..<n).map(Double.init) }
        return (0..<nombre).map { (Double($0) * Double(n - 1) / Double(nombre - 1)).rounded() }
    }

    private func ecrit(_ v: Double) -> String { JSONValeur.nombreFr(v, decimales: 1) + " " + unite }

    var body: some View {
        Chart {
            ForEach(Array(ligne.enumerated()), id: \.offset) { rang, valeur in
                if let valeur, valeur.isFinite {
                    LineMark(x: .value("Jour", Double(rang)), y: .value(nomLigne, valeur), series: .value("Série", nomLigne))
                        .foregroundStyle(couleur)
                        .lineStyle(StrokeStyle(lineWidth: compacte ? 2 : 2.5, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.monotone)
                }
            }
            ForEach(Array(points.enumerated()), id: \.offset) { rang, valeur in
                if let valeur, valeur.isFinite {
                    PointMark(x: .value("Jour", Double(rang)), y: .value(nomPoints, valeur))
                        .foregroundStyle(compacte ? couleur : Theme.accent)
                        .symbolSize(compacte ? 18 : 30)
                }
            }
            if let choisi {
                RuleMark(x: .value("Jour", Double(choisi)))
                    .foregroundStyle(Color.secondary.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        bulle(choisi)
                    }
            }
        }
        .chartXScale(domain: -0.3...(Double(max(etiquettes.count - 1, 1)) + 0.3))
        .chartYScale(domain: etendue)
        .chartXAxis {
            AxisMarks(values: reperes) { valeur in
                AxisValueLabel {
                    if let x = valeur.as(Double.self), etiquettes.indices.contains(Int(x.rounded())) {
                        Text(etiquettes[Int(x.rounded())]).font(.caption2)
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
        .chartXSelection(value: $touche)
        .chartLegend(.hidden)
    }

    /// Ce que valent la ligne et le point au jour touché.
    private func bulle(_ rang: Int) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(etiquettes[rang]).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            if let v = points.indices.contains(rang) ? points[rang] : nil {
                Text("\(nomPoints) : \(ecrit(v))").font(.caption2.weight(.semibold)).monospacedDigit()
            }
            if !compacte, let v = ligne.indices.contains(rang) ? ligne[rang] : nil {
                Text("\(nomLigne) : \(ecrit(v))").font(.caption2).monospacedDigit()
            }
        }
        .padding(8)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .shadow(color: Color.black.opacity(0.12), radius: 6, y: 2)
    }
}

/// La fenêtre « Mesures » : le poids, la composition du corps (ce que donne une balance à impédance), les
/// mensurations au mètre ruban. Un champ laissé vide n'est pas noté.
struct FeuilleMesures: View {
    @State var saisie: SaisieMesures
    let enregistrer: (SaisieMesures) -> Void
    @Environment(\.dismiss) private var fermer
    @FocusState private var champ: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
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
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(saisie.titre)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Annuler") { fermer() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Enregistrer") {
                        champ = nil
                        enregistrer(saisie)
                        fermer()
                    }
                    .fontWeight(.semibold)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { champ = nil }.fontWeight(.semibold)
                }
            }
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
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 26, alignment: .leading)
            }
        }
    }
}
