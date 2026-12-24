import SwiftUI
import Charts
import AskesisCoeur

/// Progrès › Muscu : les chiffres de la période, ta force, la progression d'un exercice, les records, le niveau de
/// force, les séances par mois et par groupe, les programmes.
struct SectionsProgresMuscu: View {
    let muscu: ProgresMuscu
    var zones: ProgresZones?
    let choisir: (String) -> Void
    /// Ouvre la fenêtre d'un programme (sa dernière séance en détail).
    var ouvrirProgramme: (ProgresMuscu.Programme) -> Void = { _ in }
    var zonesPersonnalisees = false
    var reglerZones: () -> Void = {}

    /// « hausse », « baisse » → la couleur d'une évolution ; le reste, discret.
    private static func sens(_ s: String) -> String { s == "hausse" ? "bon" : s == "baisse" ? "mauvais" : "" }

    var body: some View {
        Section {
            HStack(alignment: .top, spacing: 10) {
                ForEach(muscu.cles) { cle in
                    TuileChiffre(titre: cle.titre, valeur: cle.valeur, evolution: cle.evolution, sens: Self.sens(cle.sens))
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
        Section {
            if let vide = muscu.forceVide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(Theme.gris)
            }
            ForEach(muscu.force) { mouvement in
                LigneForce(mouvement: mouvement)
            }
        } header: {
            Text(ProgresMuscu.titreForce)
        } footer: {
            if !muscu.force.isEmpty { Text(ProgresMuscu.legendeForce) }
        }
        if let zones {
            SectionsZones(zones: zones, personnalisees: zonesPersonnalisees, regler: reglerZones)
        }
        Section(ProgresMuscu.titreProgression) {
            if muscu.exercices.isEmpty {
                Text(ProgresMuscu.progressionAucun)
                    .font(.subheadline)
                    .foregroundStyle(Theme.gris)
            } else {
                Picker("Exercice", selection: Binding(get: { muscu.exercice ?? "" }, set: { choisir($0) })) {
                    ForEach(muscu.exercices) { exercice in
                        Text(exercice.nom).tag(exercice.id)
                    }
                }
                if let vide = muscu.progressionVide {
                    Text(vide)
                        .font(.subheadline)
                        .foregroundStyle(Theme.gris)
                } else {
                    CourbeJours(etiquettes: muscu.progression.map(\.etiquette), ligne: muscu.progression.map { $0.valeur }, points: muscu.progression.map { $0.valeur },
                                nomLigne: muscu.mesure, nomPoints: muscu.mesure, unite: Self.unite(muscu.mesure), couleur: Theme.olive, compacte: true)
                        .frame(height: 200)
                        .padding(.vertical, 4)
                        .accessibilityLabel("\(muscu.mesure), séance après séance")
                }
            }
        }
        Section(ProgresMuscu.titreRecords) {
            Color.clear.frame(height: 0).id("suite-muscu").listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            if let vide = muscu.recordsVide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(Theme.gris)
            }
            ForEach(muscu.records) { record in
                HStack(spacing: 10) {
                    Text(record.nom)
                        .font(.subheadline)
                    Spacer(minLength: 8)
                    Text(record.valeur)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Theme.oliveTexte)
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
        Section {
            Text(muscu.niveauxIntro)
                .font(.footnote)
                .foregroundStyle(Theme.gris)
            if let vide = muscu.niveauxVide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(Theme.gris)
            }
            ForEach(muscu.niveaux) { niveau in
                VStack(alignment: .leading, spacing: 4) {
                    Text(niveau.nom)
                        .font(.subheadline.weight(.semibold))
                    JaugeForce(jauge: niveau.jauge)
                }
                .padding(.vertical, 2)
            }
        } header: {
            Text(ProgresMuscu.titreNiveaux)
        }
        Section(ProgresMuscu.titreMois) {
            BarresComptes(comptes: muscu.mois, nom: "Séances")
                .frame(height: 180)
                .padding(.vertical, 4)
                .accessibilityLabel("Séances de chaque mois")
        }
        if !muscu.groupes.isEmpty {
            Section(ProgresMuscu.titreGroupes) {
                BarresComptes(comptes: muscu.groupes, nom: "Séances", horizontales: true)
                    .frame(height: max(180, CGFloat(muscu.groupes.count) * 26 + 46))
                    .padding(.vertical, 4)
                    .accessibilityLabel("Séances par groupe musculaire")
            }
        }
        Section(ProgresMuscu.titreProgrammes) {
            if let vide = muscu.programmesVide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(Theme.gris)
            }
            ForEach(muscu.programmes) { programme in
                Button { ouvrirProgramme(programme) } label: {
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
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Ouvre la dernière séance de ce programme")
            }
        }
    }

    /// L'unité d'une mesure : « (kg) » → « kg ».
    private static func unite(_ mesure: String) -> String {
        mesure.contains("(kg)") ? "kg" : mesure.contains("secondes") ? "s" : "rép."
    }
}

/// Un exercice de « Ta force » : son nom, sa meilleure série, sa petite courbe, son 1RM estimé et ce qu'il a gagné.
struct LigneForce: View {
    let mouvement: ProgresMuscu.Mouvement

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(mouvement.nom)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                Text(mouvement.serie)
                    .font(.caption)
                    .foregroundStyle(Theme.gris)
                    .lineLimit(2)
            }
            Spacer(minLength: 6)
            if mouvement.courbe.count >= 2 {
                MiniCourbe(valeurs: mouvement.courbe)
                    .frame(width: 64, height: 30)
            }
            VStack(alignment: .trailing, spacing: 2) {
                if !mouvement.valeur.isEmpty {
                    Text(mouvement.valeur)
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                }
                if !mouvement.evolution.isEmpty {
                    Text(mouvement.evolution)
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(TeinteSens.couleur(mouvement.sens))
                }
            }
            .frame(minWidth: 52, alignment: .trailing)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// Une petite courbe sans axes, pour montrer d'un coup d'œil d'où l'on vient.
struct MiniCourbe: View {
    let valeurs: [Double]
    var couleur: Color = Theme.olive

    private var bas: Double { valeurs.min() ?? 0 }

    var body: some View {
        Chart {
            ForEach(Array(valeurs.enumerated()), id: \.offset) { rang, valeur in
                // L'aire part du plus bas de la courbe et s'efface vers le bas (depuis zéro, elle remplissait tout en gris).
                AreaMark(x: .value("Séance", rang), yStart: .value("1RM", bas), yEnd: .value("1RM", valeur))
                    .foregroundStyle(LinearGradient(colors: [couleur.opacity(0.28), couleur.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Séance", rang), y: .value("1RM", valeur))
                    .foregroundStyle(couleur)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartYScale(domain: .automatic(includesZero: false))
        .chartLegend(.hidden)
        .accessibilityHidden(true)
    }
}

/// Des nombres de séances : par mois (colonnes) ou par groupe musculaire (barres couchées).
struct BarresComptes: View {
    let comptes: [ProgresMuscu.Compte]
    let nom: String
    var horizontales = false

    var body: some View {
        Chart(comptes) { compte in
            if horizontales {
                BarMark(x: .value(nom, compte.n), y: .value("Groupe", compte.etiquette))
                    .foregroundStyle(LinearGradient(colors: Degrade.olive, startPoint: .leading, endPoint: .trailing))
                    .cornerRadius(5)
                    .annotation(position: .trailing, spacing: 4) {
                        Text("\(compte.n)").font(.caption2).foregroundStyle(Theme.gris).monospacedDigit()
                    }
            } else {
                BarMark(x: .value("Mois", compte.etiquette), y: .value(nom, compte.n))
                    .foregroundStyle(LinearGradient(colors: Array(Degrade.olive.reversed()), startPoint: .top, endPoint: .bottom))
                    .cornerRadius(5)
            }
        }
        .chartXAxis {
            if horizontales {
                AxisMarks(position: .bottom) { _ in AxisGridLine(); AxisValueLabel().font(.caption2) }
            } else {
                AxisMarks { _ in AxisValueLabel().font(.caption2) }
            }
        }
        .chartYAxis {
            if horizontales {
                AxisMarks { _ in AxisValueLabel().font(.caption) }
            } else {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in AxisGridLine(); AxisValueLabel().font(.caption2) }
            }
        }
        .chartLegend(.hidden)
    }
}
