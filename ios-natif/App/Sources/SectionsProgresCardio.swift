import SwiftUI
import Charts
import AskesisCoeur

/// La couleur d'une évolution : « bon » en vert, « mauvais » en rouge, le reste discret.
enum TeinteSens {
    static func couleur(_ sens: String) -> Color {
        sens == "bon" ? Theme.accent : sens == "mauvais" ? Theme.alerte : Color.secondary
    }
}

/// Progrès › Cardio : la semaine en cours, la période, les minutes semaine par semaine, l'allure, les records, les pas.
struct SectionsProgresCardio: View {
    let cardio: ProgresCardio
    let choisir: (String) -> Void

    var body: some View {
        Section {
            HStack(spacing: 16) {
                AnneauPart(part: cardio.semaine.part, texte: cardio.semaine.pourcent)
                    .frame(width: 78, height: 78)
                VStack(alignment: .leading, spacing: 3) {
                    Text(ProgresCardio.titreSemaine)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(cardio.semaine.minutes)
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text(cardio.semaine.sur)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    Text(cardio.semaine.conseil)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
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
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
        Section(ProgresCardio.titreSemaines) {
            BarresSemaines(barres: cardio.barres, objectif: cardio.objectif)
                .frame(height: 220)
                .padding(.vertical, 4)
                .accessibilityLabel("Minutes de cardio par semaine, par intensité, face à l'objectif de \(Int(cardio.objectif)) minutes")
            LegendeIntensites()
            Text(cardio.noteSemaines)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        Section(ProgresCardio.titreAllure) {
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
                    .frame(height: 200)
                    .padding(.vertical, 4)
                    .accessibilityLabel("\(cardio.nomAllure) sortie après sortie")
            }
            Text(cardio.noteAllure)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        Section(ProgresCardio.titreRecords) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(cardio.records) { record in
                    TuileRecord(record: record)
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .id("suite-cardio")
        }
        Section(ProgresCardio.titrePas) {
            if let pas = cardio.pas {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(pas)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(ProgresCardio.legendePas)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if !cardio.evolutionPas.isEmpty {
                        Text(cardio.evolutionPas)
                            .font(.footnote.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(TeinteSens.couleur(cardio.sensPas))
                    }
                }
                .accessibilityElement(children: .combine)
            } else if let vide = cardio.pasVide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if cardio.pasParJour.contains(where: { ($0 ?? 0) > 0 }) {
                CourbeObjectif(etiquettes: cardio.etiquettes, valeurs: cardio.pasParJour, objectifs: cardio.pasParJour.map { _ in nil }, weekEnds: [], nom: "Pas", unite: "",
                               couleur: Theme.cardio)
                    .frame(height: 180)
                    .padding(.vertical, 4)
                    .accessibilityLabel("Pas de chaque jour de la période")
            }
        }
    }
}

/// Un anneau rempli selon une part (de 0 à 1), son pourcentage au centre.
struct AnneauPart: View {
    let part: Double
    let texte: String

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.1), lineWidth: 8)
            Circle()
                .trim(from: 0, to: max(0, min(1, part)))
                .stroke(LinearGradient(colors: Degrade.orange, startPoint: .top, endPoint: .bottom), style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(texte)
                .font(.footnote.weight(.bold))
                .monospacedDigit()
        }
        .padding(4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(texte)
    }
}

/// Un chiffre de la période : son nom, sa valeur et son unité, puis ce qui a changé (en couleur selon le sens).
struct TuileChiffre: View {
    let titre: String
    let valeur: String
    var unite = ""
    var evolution = ""
    var sens = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titre)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(valeur)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !unite.isEmpty {
                    Text(unite)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            if !evolution.isEmpty {
                Text(evolution)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(TeinteSens.couleur(sens))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
        .padding(14)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Un record : sa valeur en grand, ce que c'est, quand.
struct TuileRecord: View {
    let record: ProgresCardio.Record

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(record.valeur)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(record.titre)
                .font(.caption.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            if !record.sous.isEmpty {
                Text(record.sous)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 80, alignment: .topLeading)
        .padding(12)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// La légende des barres : les trois intensités, puis la ligne d'objectif.
struct LegendeIntensites: View {
    var body: some View {
        HStack(spacing: 12) {
            ForEach(0..<3, id: \.self) { rang in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(TeintesIntensite.fond(Double(rang + 1)))
                        .frame(width: 10, height: 10)
                    Text(ProgresCardio.legende[rang])
                }
            }
            HStack(spacing: 5) {
                Rectangle()
                    .fill(Color.primary.opacity(0.7))
                    .frame(width: 14, height: 1.5)
                Text(ProgresCardio.legende[3])
            }
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityHidden(true)
    }
}

/// Ce qui s'affiche au-dessus d'un graphique quand on le touche : un titre, puis une ligne par valeur.
struct BulleGraphique: View {
    let titre: String
    let lignes: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(titre)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            ForEach(Array(lignes.enumerated()), id: \.offset) { _, ligne in
                Text(ligne)
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
            }
        }
        .padding(8)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .shadow(color: Color.black.opacity(0.12), radius: 6, y: 2)
    }
}

/// Les minutes de chaque semaine, empilées par intensité (du plus facile en bas au plus intense en haut), face à la
/// ligne d'objectif. Toucher une barre montre sa semaine.
struct BarresSemaines: View {
    let barres: [ProgresCardio.Barre]
    let objectif: Double
    @State private var touchee: String?

    /// Les semaines dont la date s'écrit sous l'axe : cinq au plus, réparties.
    private var reperes: [String] {
        let n = barres.count
        guard n > 6 else { return barres.map(\.lundi) }
        return (0..<5).map { barres[Int((Double($0) * Double(n - 1) / 4).rounded())].lundi }
    }

    private var plafond: Double {
        max(objectif + 30, (barres.map(\.total).max() ?? 0) * 1.08)
    }

    private var largeur: MarkDimension { barres.count <= 10 ? .fixed(22) : .ratio(0.7) }

    private func minutes(_ v: Double) -> String { JSONValeur.nombreFr(v, decimales: 0) + " min" }

    var body: some View {
        Chart {
            ForEach(barres) { barre in
                BarMark(x: .value("Semaine", barre.lundi), y: .value("Minutes", barre.facile), width: largeur)
                    .foregroundStyle(TeintesIntensite.fond(1))
                BarMark(x: .value("Semaine", barre.lundi), y: .value("Minutes", barre.moderee), width: largeur)
                    .foregroundStyle(TeintesIntensite.fond(2))
                BarMark(x: .value("Semaine", barre.lundi), y: .value("Minutes", barre.intense), width: largeur)
                    .foregroundStyle(TeintesIntensite.fond(3))
            }
            RuleMark(y: .value("Objectif", objectif))
                .foregroundStyle(Color.primary.opacity(0.7))
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            if let touchee, let barre = barres.first(where: { $0.lundi == touchee }) {
                RuleMark(x: .value("Semaine", touchee))
                    .foregroundStyle(Color.secondary.opacity(0.35))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        BulleGraphique(titre: "Semaine du \(barre.etiquette)", lignes: lignes(barre))
                    }
            }
        }
        .chartYScale(domain: 0...plafond)
        .chartXAxis {
            AxisMarks(values: reperes) { valeur in
                AxisValueLabel {
                    if let lundi = valeur.as(String.self), let barre = barres.first(where: { $0.lundi == lundi }) {
                        Text(barre.etiquette).font(.caption2)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { valeur in
                AxisGridLine()
                AxisValueLabel {
                    if let v = valeur.as(Double.self) {
                        Text(JSONValeur.nombreFr(v, decimales: 0)).font(.caption2).monospacedDigit()
                    }
                }
            }
        }
        .chartXSelection(value: $touchee)
        .chartLegend(.hidden)
    }

    private func lignes(_ barre: ProgresCardio.Barre) -> [String] {
        var lignes: [String] = []
        if barre.facile > 0 { lignes.append("\(ProgresCardio.legende[0]) : \(minutes(barre.facile))") }
        if barre.moderee > 0 { lignes.append("\(ProgresCardio.legende[1]) : \(minutes(barre.moderee))") }
        if barre.intense > 0 { lignes.append("\(ProgresCardio.legende[2]) : \(minutes(barre.intense))") }
        return lignes.isEmpty ? ["Aucune séance"] : lignes + ["Total : \(minutes(barre.total))"]
    }
}

/// L'allure sortie après sortie. En minutes, l'axe est retourné : plus la courbe monte, plus on va vite. Toucher la
/// courbe montre une sortie.
struct CourbeAllure: View {
    let points: [ProgresCardio.Point]
    let enMinutes: Bool
    let nom: String
    @State private var touche: Double?

    private var choisi: ProgresCardio.Point? {
        guard let touche else { return nil }
        let rang = Int(touche.rounded())
        return points.indices.contains(rang) ? points[rang] : nil
    }

    /// La moins bonne sortie de la période : le pied de l'aire.
    private var pire: Double {
        let valeurs = points.map(\.valeur)
        return (enMinutes ? valeurs.max() : valeurs.min()) ?? 0
    }

    private var reperes: [Double] {
        let n = points.count
        guard n > 4 else { return (0..<n).map(Double.init) }
        return (0..<4).map { (Double($0) * Double(n - 1) / 3).rounded() }
    }

    var body: some View {
        Chart {
            ForEach(points) { point in
                AreaMark(x: .value("Sortie", Double(point.id)), yStart: .value(nom, pire), yEnd: .value(nom, point.valeur))
                    .foregroundStyle(LinearGradient(colors: [Theme.cardio.opacity(0.26), Theme.cardio.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Sortie", Double(point.id)), y: .value(nom, point.valeur))
                    .foregroundStyle(Theme.cardio)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)
                PointMark(x: .value("Sortie", Double(point.id)), y: .value(nom, point.valeur))
                    .foregroundStyle(Theme.cardio)
                    .symbolSize(28)
            }
            if let choisi {
                RuleMark(x: .value("Sortie", Double(choisi.id)))
                    .foregroundStyle(Color.secondary.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        BulleGraphique(titre: choisi.etiquette, lignes: [choisi.texte])
                    }
            }
        }
        .chartXScale(domain: -0.3...(Double(max(points.count - 1, 1)) + 0.3))
        .chartYScale(domain: .automatic(includesZero: false, reversed: enMinutes))
        .chartXAxis {
            AxisMarks(values: reperes) { valeur in
                let rang = Int((valeur.as(Double.self) ?? 0).rounded())
                AxisValueLabel(anchor: rang == 0 ? .topLeading : rang >= points.count - 1 ? .topTrailing : .top) {
                    if points.indices.contains(rang) {
                        Text(points[rang].etiquette).font(.caption2)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { valeur in
                AxisGridLine()
                AxisValueLabel {
                    if let v = valeur.as(Double.self) {
                        Text(ProgresCardio.ecrire(v, enMinutes: enMinutes)).font(.caption2).monospacedDigit()
                    }
                }
            }
        }
        .chartXSelection(value: $touche)
        .chartLegend(.hidden)
    }
}
