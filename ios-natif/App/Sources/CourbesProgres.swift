import SwiftUI
import Charts
import AskesisCoeur

// Les chiffres et les courbes de Progrès, jour par jour.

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

/// Une mesure de la composition : sa dernière valeur, son écart, sa courbe.
struct CaseCompo: View {
    let compo: ProgresCorps.Compo
    let etiquettes: [String]
    let couleur: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(compo.texte)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                if let ecart = compo.ecart {
                    Text(ecart + " sur la période")
                        .font(.subheadline)
                        .foregroundStyle(Theme.gris)
                }
            }
            .monospacedDigit()
            CourbeJours(etiquettes: etiquettes, ligne: compo.valeurs, points: compo.valeurs, nomLigne: compo.nom, nomPoints: compo.nom, unite: "%", couleur: couleur, compacte: true)
                .frame(height: 150)
        }
        .padding(.vertical, 4)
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
