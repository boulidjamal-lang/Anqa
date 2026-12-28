import SwiftUI
import AskesisCoeur

/// Un jour écrit AAAA-MM-JJ, en date de l'appareil (le milieu du jour) — pour les sélecteurs de date.
enum JourCivil {
    static func date(_ jour: String) -> Date? {
        let parties = jour.split(separator: "-").compactMap { Int($0) }
        guard parties.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parties[0], month: parties[1], day: parties[2], hour: 12))
    }
}

/// Ce qui s'ouvre depuis la page de Progrès : le détail d'une ligne (il porte le nom de son sujet, `Reperes.Sujet`), puis ses chiffres.
enum LieuProgres: String {
    case poids, repas, force, cardio
    case composition, mensurations
    case proteines, eau, macros, aliments, regularite, chiffres
    case muscles, records, niveau, exercice, seances
    case pas, minutes, allure

    /// En haut de la page : court, la période est à côté.
    var titre: String {
        switch self {
        case .poids: return "Poids"
        case .repas: return "Repas"
        case .force: return "Force"
        case .cardio: return "Cardio"
        case .composition: return "Gras et muscle"
        case .mensurations: return "Mensurations"
        case .proteines: return "Protéines"
        case .eau: return "Eau"
        case .macros: return "Macros"
        case .aliments: return "Tes aliments"
        case .regularite: return "Ta régularité"
        case .chiffres: return "Chiffres"
        case .muscles: return "Tes muscles"
        case .records: return "Tes records"
        case .niveau: return "Niveau de force"
        case .exercice: return "Progression"
        case .seances: return "Tes séances"
        case .pas: return "Tes pas"
        case .minutes: return "Tes minutes"
        case .allure: return "Allure"
        }
    }

    /// Les autres disent toujours la même chose, quelle que soit la période.
    var suitLaPeriode: Bool { ![.regularite, .muscles, .niveau].contains(self) }
}

/// Ce que les pages de Progrès font faire. Un geste qui manque n'a pas de bouton : les données d'un autre compte se lisent seulement.
struct GestesProgres {
    /// Règle le poids visé.
    var viser: (() -> Void)?
    var pesees: (() -> Void)?
    /// Les mesures du jour ; vrai : les mensurations d'abord.
    var mesurer: ((Bool) -> Void)?
    var photos: (() -> Void)?
    /// Explique la dépense réelle, calcul à l'appui.
    var expliquer: ((ExplicationMaintenance) -> Void)?
    /// La dernière séance d'un programme.
    var programme: ((ProgresMuscu.Programme) -> Void)?
    /// Règle les zones de volume.
    var zones: (() -> Void)?
    var zonesPersonnalisees = false

    /// Le bouton qui note les mesures du jour, les mensurations ou la composition d'abord.
    func noter(mensurations: Bool) -> (() -> Void)? {
        guard let mesurer else { return nil }
        return { mesurer(mensurations) }
    }
}

/// Une page ouverte par-dessus celle de Progrès : son nom, la période quand elle compte, et de quoi revenir.
struct PageLieu: View {
    let lieu: LieuProgres
    let modele: ModeleProgres
    let gestes: GestesProgres
    let choisir: (String) -> Void
    let ouvrir: (LieuProgres) -> Void

    var body: some View {
        contenu
            .navigationTitle(lieu.titre)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if lieu.suitLaPeriode {
                    ToolbarItem(placement: .topBarTrailing) { MenuPeriode(modele: modele, choisir: choisir) }
                }
            }
    }

    @ViewBuilder
    private var contenu: some View {
        switch lieu {
        case .poids: if let d = modele.detailPoids { PagePoids(detail: d, modele: modele, gestes: gestes, ouvrir: ouvrir) }
        case .repas: if let d = modele.detailRepas { PageRepas(detail: d, modele: modele, gestes: gestes, ouvrir: ouvrir) }
        case .force: if let d = modele.detailForce { PageForce(detail: d, modele: modele, ouvrir: ouvrir) }
        case .cardio: if let d = modele.detailCardio { PageCardio(detail: d, modele: modele, ouvrir: ouvrir) }
        default: SuiteProgres(lieu: lieu, modele: modele, gestes: gestes)
        }
    }
}

/// La période de tous les détails : 7 jours, 30 jours, 3 mois… ou une plage à soi.
struct MenuPeriode: View {
    let modele: ModeleProgres
    let choisir: (String) -> Void

    var body: some View {
        Menu {
            Picker("Période", selection: Binding(get: { modele.periode.cle }, set: { choisir($0) })) {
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
            .fixedSize()
        }
        .accessibilityLabel("Période analysée : \(modele.periode.libelle)")
    }
}

/// Une plage choisie à la main : du … au …, parmi les 365 derniers jours.
struct PlageChoisie: View {
    let modele: ModeleProgres
    @Environment(Application.self) private var application

    var body: some View {
        let premier = JourCivil.date(modele.premierJour) ?? Date.distantPast, dernier = JourCivil.date(application.aujourdHui()) ?? Date()
        DatePicker("Du", selection: Binding(get: { JourCivil.date(modele.debut) ?? dernier }, set: { modele.regler(debut: Jours.jour($0)) }), in: premier...dernier, displayedComponents: .date)
        DatePicker("au", selection: Binding(get: { JourCivil.date(modele.fin) ?? dernier }, set: { modele.regler(fin: Jours.jour($0)) }), in: premier...dernier, displayedComponents: .date)
        Text(modele.duree)
            .font(.footnote)
            .foregroundStyle(Theme.gris)
    }
}

// MARK: Le détail d'une ligne

/// Un détail, posé sur le fond comme la page : sa grande phrase, puis son dessin et ses lignes.
struct PageDetail<Contenu: View>: View {
    let modele: ModeleProgres
    let titre: String
    let sous: String
    @ViewBuilder let contenu: Contenu
    @Environment(\.margeBarreOlive) private var marge

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if case .perso = modele.periode {
                    VStack(alignment: .leading, spacing: 8) { PlageChoisie(modele: modele) }
                        .padding(14)
                        .carteOlive(20)
                        .padding(.bottom, 20)
                }
                TitreDetail(texte: titre)
                Text(ressort: sous)
                    .font(.system(size: 15, weight: .medium))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 5)
                    .padding(.bottom, 16)
                contenu
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, PageProgres.bord)
            .padding(.top, 10)
            .padding(.bottom, 14)
        }
        .margeBas(marge)
        .background { Theme.fond.ignoresSafeArea() }
    }
}

/// La grande phrase d'un détail, en deux lignes serrées. Trop longue pour l'écran, elle rapetisse, les deux lignes ensemble.
private struct TitreDetail: View {
    let texte: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            ecrit(33)
            ecrit(29.5)
            ecrit(26)
            ecrit(22)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(texte.replacingOccurrences(of: "\n", with: " "))
        .accessibilityAddTraits(.isHeader)
    }

    private func ecrit(_ taille: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: -0.09 * taille) {
            ForEach(Array(texte.components(separatedBy: "\n").enumerated()), id: \.offset) { _, ligne in
                Text(ligne).font(.system(size: taille, weight: .heavy, design: .rounded))
            }
        }
        .foregroundStyle(Theme.encre)
        .fixedSize()
    }
}

/// Une phrase sous un dessin (« **6 jours réussis** sur les 20 que tu as notés. »).
private struct PhraseDetail: View {
    let texte: String
    var taille: CGFloat = 15

    var body: some View {
        if !texte.isEmpty {
            Text(ressort: texte)
                .font(.system(size: taille, weight: .medium))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 5)
        }
    }
}

/// Le titre d'une partie d'un détail, et sa légende.
private struct TitrePartie<Legende: View>: View {
    let texte: String
    @ViewBuilder let legende: Legende

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(texte)
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.encre)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            legende
        }
        .lineLimit(1)
    }
}

/// Le poids : la courbe des pesées, ce qu'il reste jusqu'au drapeau, et ce qui se mesure.
private struct PagePoids: View {
    let detail: DetailPoids
    let modele: ModeleProgres
    let gestes: GestesProgres
    let ouvrir: (LieuProgres) -> Void
    @Environment(\.ecranDeDemonstration) private var demonstration

    var body: some View {
        PageDetail(modele: modele, titre: detail.titre, sous: detail.sous) {
            if let courbe = detail.courbe {
                DessinTouchable(quoi: courbe, lu: "Ta courbe de poids", depart: demonstration == "courbe-7j" ? courbe.pesees.count - 2 : nil)
                    .id(modele.periode)
                PhraseDetail(texte: detail.evolution)
                PhraseDetail(texte: DetailPoids.note, taille: 13.5)
            } else if let vide = detail.vide {
                PhraseDetail(texte: vide).padding(.vertical, 18)
            }
            liens.padding(.top, 14)
        }
    }

    private var liens: some View {
        VStack(spacing: 0) {
            if let viser = gestes.viser { LienDetail(symbole: "target", titre: "Ton objectif", valeur: detail.but, ouvrir: viser) }
            if let pesees = gestes.pesees { LienDetail(symbole: "scalemass.fill", titre: "Tes pesées", valeur: detail.pesees, ouvrir: pesees) }
            LienDetail(symbole: "figure.arms.open", titre: "Masse grasse et muscle", valeur: detail.gras) { ouvrir(.composition) }
            LienDetail(symbole: "ruler.fill", titre: "Tour de taille et mensurations", valeur: detail.taille) { ouvrir(.mensurations) }
            if let photos = gestes.photos { LienDetail(symbole: "camera.fill", titre: "Photos avant / après", ouvrir: photos) }
        }
    }
}

/// Les repas : un bâton par jour face à l'idéal, les protéines, l'eau, et ce qui se compte.
private struct PageRepas: View {
    let detail: DetailRepas
    let modele: ModeleProgres
    let gestes: GestesProgres
    let ouvrir: (LieuProgres) -> Void

    var body: some View {
        PageDetail(modele: modele, titre: detail.titre, sous: detail.sous) {
            if detail.batons.batons.contains(where: { $0.part != nil }) {
                DessinTouchable(quoi: detail.batons, lu: "Ce que tu as mangé, face à l'idéal")
                    .id(modele.periode)
                PhraseDetail(texte: detail.compte)
                ForEach(detail.notes, id: \.self) { PhraseDetail(texte: $0) }
            }
            LigneRepere(ligne: detail.proteines, premiere: true) { ouvrir(.proteines) }.padding(.top, 8)
            LigneRepere(ligne: detail.eau) { ouvrir(.eau) }
            LienDetail(symbole: "chart.pie.fill", titre: "Glucides et lipides") { ouvrir(.macros) }
            LienDetail(symbole: "fork.knife", titre: "Tes aliments les plus mangés") { ouvrir(.aliments) }
            LienDetail(symbole: "calendar", titre: "Ta régularité", valeur: modele.synthese?.serie.replacingOccurrences(of: "🔥 ", with: "") ?? "") { ouvrir(.regularite) }
            if let m = modele.synthese?.maintenance, let expliquer = gestes.expliquer {
                LienDetail(symbole: "flame.fill", titre: "Ce que tu dépenses vraiment", valeur: m.valeur) { expliquer(m.explication) }
            }
            LienDetail(symbole: "chart.bar.fill", titre: "Tous les chiffres") { ouvrir(.chiffres) }
        }
    }
}

/// La force : ce que l'on soulevait et ce que l'on soulève, les muscles de la semaine, et la suite.
private struct PageForce: View {
    let detail: DetailForce
    let modele: ModeleProgres
    let ouvrir: (LieuProgres) -> Void
    /// Tous les exercices ; les quatre plus pratiqués, sinon.
    @State private var tous = false

    var body: some View {
        PageDetail(modele: modele, titre: detail.titre, sous: detail.sous) {
            if !detail.leves.isEmpty { charges.padding(.bottom, detail.leves.count > 4 ? 4 : 18) }
            if let semaine = modele.semaine {
                SemaineMuscu(corps: semaine, femme: modele.femme, titre: "Tes muscles cette semaine", compter: false) { ouvrir(.muscles) }
                    .padding(.bottom, 8)
            }
            LienDetail(symbole: "trophy.fill", titre: "Tes records", valeur: detail.records) { ouvrir(.records) }
            LienDetail(symbole: "gauge.with.needle.fill", titre: "Ton niveau de force") { ouvrir(.niveau) }
            LienDetail(symbole: "chart.line.uptrend.xyaxis", titre: "Progression par exercice") { ouvrir(.exercice) }
            LienDetail(symbole: "calendar", titre: "Tes séances", valeur: detail.seances) { ouvrir(.seances) }
        }
    }

    private var charges: some View {
        let montres = tous ? detail.leves : Array(detail.leves.prefix(4))
        // Les barres se mesurent à la plus lourde de celles qu'on voit.
        let plein = montres.map { max($0.part, $0.partAvant) }.max() ?? 1
        return VStack(alignment: .leading, spacing: 0) {
            TitrePartie(texte: "Ce que tu soulèves") {
                HStack(spacing: 6) {
                    Circle().fill(Theme.sable).frame(width: 10, height: 10)
                    Text("avant")
                    Circle().fill(Theme.olive).frame(width: 10, height: 10).padding(.leading, 7)
                    Text("gagné")
                }
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Theme.gris)
                .accessibilityHidden(true)
            }
            ForEach(montres) { leve in
                LigneLeve(leve: leve, echelle: 0.94 / max(plein, 0.01), premiere: leve.id == detail.leves.first?.id) {
                    modele.choisir(exercice: leve.id)
                    ouvrir(.exercice)
                }
            }
            if detail.leves.count > 4 {
                Button(tous ? "Voir les 4 premiers" : "Voir les \(detail.leves.count - 4) autres") { withAnimation(.snappy) { tous.toggle() } }
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.accent)
                    .frame(minHeight: 44)
            }
        }
    }
}

/// Un exercice : sa charge d'avant, celle de maintenant, et ce qui a été gagné au bout de la barre. Le toucher ouvre sa progression.
private struct LigneLeve: View {
    let leve: DetailForce.Leve
    /// Ce qui amène la plus lourde presque au bout.
    let echelle: Double
    let premiere: Bool
    let ouvrir: () -> Void

    var body: some View {
        Button(action: ouvrir) {
            VStack(spacing: 7) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(leve.nom)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.encre)
                        .minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    chiffres.fixedSize()
                }
                .lineLimit(1)
                barre
            }
            .padding(.top, 9)
            .padding(.bottom, 10)
            .overlay(alignment: .top) { if !premiere { TraitFin() } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.pose)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lu)
        .accessibilityHint("Ouvre sa progression")
        .accessibilityAddTraits(.isButton)
    }

    private var chiffres: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            if leve.nouveau {
                Text("nouveau").font(.system(size: 12.5, weight: .medium)).foregroundStyle(Theme.gris)
            } else if !leve.avant.isEmpty {
                Text(leve.avant).font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(Theme.gris)
                Image(systemName: "arrow.right").font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.gris)
            }
            Text(leve.maintenant).font(.system(size: 16, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre)
            if !leve.suite.isEmpty { Text(leve.suite).font(.system(size: 12.5, weight: .medium)).foregroundStyle(Theme.gris) }
        }
        .monospacedDigit()
    }

    private var barre: some View {
        GeometryReader { g in
            let part = CGFloat(max(0, min(1, leve.part * echelle))), avant = leve.partAvant > 0 ? min(part, CGFloat(leve.partAvant * echelle)) : part
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.creuxSurFond.opacity(0.65))
                Capsule().fill(Theme.olive).frame(width: g.size.width * part)
                Capsule().fill(Theme.sable).frame(width: g.size.width * avant)
            }
        }
        .frame(height: 12)
    }

    private var lu: String {
        let maintenant = leve.suite.isEmpty ? leve.maintenant : leve.maintenant + " " + leve.suite
        return leve.nom + (leve.nouveau ? ", nouveau : " : leve.avant.isEmpty ? " : " : " : \(leve.avant), puis ") + maintenant
    }
}

/// Le cardio : les minutes de chaque semaine face à l'idéal, les pas, et la suite.
private struct PageCardio: View {
    let detail: DetailCardio
    let modele: ModeleProgres
    let ouvrir: (LieuProgres) -> Void

    var body: some View {
        PageDetail(modele: modele, titre: detail.titre, sous: detail.sous) {
            if detail.batons.batons.contains(where: { $0.part != nil }) {
                DessinTouchable(quoi: detail.batons, lu: "Tes minutes de cardio, face à l'idéal")
                    .id(modele.periode)
            }
            PhraseDetail(texte: detail.compte)
            PhraseDetail(texte: detail.semaine)
            LigneRepere(ligne: detail.pas, premiere: true) { ouvrir(.pas) }.padding(.top, 8)
            LienDetail(symbole: "stopwatch.fill", titre: "Allure et records") { ouvrir(.allure) }
            LienDetail(symbole: "chart.bar.fill", titre: "Tous les chiffres") { ouvrir(.minutes) }
        }
    }
}
