import SwiftUI
import Charts
import AskesisCoeur

/// Progrès › Résumé : la période en une phrase, quatre chiffres, la maintenance réelle, ce qui a bougé, la régularité.
struct SectionsResume: View {
    @Environment(Application.self) private var application
    let resume: ProgresResume
    /// Une action proposée sous la phrase : fixer un poids visé, ou se peser.
    let agir: (ProgresResume.Action) -> Void
    /// Ouvre l'onglet d'une tuile (« poids », « nutrition », « muscu », « activite »).
    let ouvrir: (String) -> Void
    /// Ouvre l'explication de la maintenance réelle.
    var expliquer: (ExplicationMaintenance) -> Void = { _ in }
    /// La régularité sur 20 semaines (jours suivis, objectif atteint).
    @State private var regularite: Vitrine.Regularite?

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                // Hector résume la période (la phrase reste celle de l'appli web, mot pour mot).
                HStack(alignment: .center, spacing: 10) {
                    Olive(humeur: .joyeuse, taille: 40, immobile: true)
                    Text(resume.titre)
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.gris)
                }
                Text(resume.phrase)
                    .font(.system(size: 21, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.encre)
                    .fixedSize(horizontal: false, vertical: true)
                sous
                if let courbe = resume.courbe {
                    CourbeHeros(courbe: courbe)
                        .aspectRatio(ProgresResume.Courbe.largeur / ProgresResume.Courbe.hauteur, contentMode: .fit)
                        .accessibilityLabel(courbe.description)
                }
                HStack(spacing: 10) {
                    puce(resume.force, "force (1RM est.)")
                    puce(resume.joursDansLaCible, "jours dans la cible")
                }
            }
            .padding(.vertical, 6)
        }
        Section {
            let colonnes = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
            LazyVGrid(columns: colonnes, spacing: 12) {
                ForEach(resume.tuiles) { tuile in
                    TuileResume(tuile: tuile) { ouvrir(tuile.onglet) }
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
        Section {
            Button { expliquer(resume.maintenance.explication) } label: {
            HStack(spacing: 16) {
                AnneauPart(part: resume.maintenance.part, texte: resume.maintenance.anneau)
                    .id("suite-resume")
                    .frame(width: 78, height: 78)
                VStack(alignment: .leading, spacing: 3) {
                    Text(resume.maintenance.titre)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.gris)
                    Text(resume.maintenance.valeur)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(resume.maintenance.texte)
                        .font(.footnote)
                        .foregroundStyle(Theme.gris)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Explique ce chiffre, calcul à l'appui")
        }
        if !resume.faits.isEmpty {
            Section(ProgresResume.titreFaits) {
                ForEach(resume.faits) { fait in
                    HStack(alignment: .top, spacing: 12) {
                        Text(fait.icone)
                            .font(.body)
                            .frame(width: 34, height: 34)
                            .background(TeinteFait.couleur(fait.teinte).opacity(0.18), in: Circle())
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            (Text(fait.gras).fontWeight(.semibold) + Text(fait.suite))
                                .font(.subheadline)
                            Text(fait.sous)
                                .font(.footnote)
                                .foregroundStyle(Theme.gris)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        Section(ProgresResume.titreRegularite) {
            if resume.serie.isEmpty {
                Text(resume.serieSuite)
                    .font(.subheadline)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(resume.serie).font(.subheadline.weight(.bold))
                    Text(resume.serieSuite).font(.footnote).foregroundStyle(Theme.gris)
                }
            }
            // La grille de 20 semaines (celle qui était dans le profil).
            Group {
                if let regularite {
                    GrilleRegularite(regularite: regularite, titre: false)
                } else {
                    Color.clear.frame(height: 150)
                }
            }
            .id("regularite")
        }
        .task(id: application.version) {
            guard let coffre = application.depot?.coffre else { return }
            regularite = Calculs(coffre: coffre, aujourdHui: application.aujourdHui()).regularite()
        }
    }

    /// Sous la phrase : la projection, ou une invitation dont le début est un bouton.
    @ViewBuilder
    private var sous: some View {
        if let action = resume.action {
            (Text(resume.texteAction).foregroundColor(Theme.accent).fontWeight(.semibold) + Text(resume.sous))
                .font(.footnote)
                .foregroundStyle(Theme.gris)
                .fixedSize(horizontal: false, vertical: true)
                .onTapGesture { agir(action) }
                .accessibilityAddTraits(.isButton)
        } else {
            Text(resume.sous)
                .font(.footnote)
                .foregroundStyle(Theme.gris)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func puce(_ valeur: String, _ nom: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(valeur).font(.system(size: 20, weight: .heavy, design: .rounded)).monospacedDigit().foregroundStyle(Theme.encre)
            Text(nom).font(.caption.weight(.bold)).foregroundStyle(Theme.gris)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .tuilePastel(.sable, rayon: 16)
        .accessibilityElement(children: .combine)
    }
}

/// La couleur d'un fait.
enum TeinteFait {
    static func couleur(_ teinte: String) -> Color {
        switch teinte {
        case "or", "vert": return Theme.olive
        case "orange": return Theme.attention
        case "rouge": return Theme.alerte
        default: return Theme.gris
        }
    }
}

/// La courbe de poids du héros : les pesées en points, la tendance en ligne, la projection en pointillés jusqu'à la
/// cible (le poids visé, ou quatre semaines au rythme actuel). Dessinée dans le repère du web (358 × 132).
struct CourbeHeros: View {
    let courbe: ProgresResume.Courbe

    var body: some View {
        Canvas { contexte, taille in
            let k = taille.width / ProgresResume.Courbe.largeur
            func p(_ pt: ProgresResume.Point) -> CGPoint { CGPoint(x: pt.x * k, y: pt.y * k) }
            // La tendance en olive ; la projection la prolonge en pointillés.
            let encre = Theme.olive
            for pt in courbe.pesees {
                contexte.fill(Path(ellipseIn: CGRect(x: p(pt).x - 2.4 * k, y: p(pt).y - 2.4 * k, width: 4.8 * k, height: 4.8 * k)), with: .color(Theme.olive.opacity(0.45)))
            }
            var ligne = Path()
            for (rang, pt) in courbe.tendance.enumerated() { if rang == 0 { ligne.move(to: p(pt)) } else { ligne.addLine(to: p(pt)) } }
            contexte.stroke(ligne, with: .color(encre), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            if let bout = courbe.projection {
                var tirets = Path()
                tirets.move(to: p(courbe.derniere))
                tirets.addLine(to: p(bout))
                contexte.stroke(tirets, with: .color(Theme.oliveTexte), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 4]))
                contexte.stroke(Path(ellipseIn: CGRect(x: p(bout).x - 4 * k, y: p(bout).y - 4 * k, width: 8 * k, height: 8 * k)), with: .color(Theme.oliveTexte), lineWidth: 2)
            }
            contexte.fill(Path(ellipseIn: CGRect(x: p(courbe.derniere).x - 5 * k, y: p(courbe.derniere).y - 5 * k, width: 10 * k, height: 10 * k)), with: .color(encre))
            let hauteurTexte = (ProgresResume.Courbe.hauteur - 3) * k
            func texte(_ t: String, _ x: CGFloat, _ y: CGFloat, _ ancre: UnitPoint) {
                contexte.draw(Text(t).font(.system(size: 10, weight: .semibold, design: .rounded)).foregroundColor(Theme.gris), at: CGPoint(x: x, y: y), anchor: ancre)
            }
            texte(courbe.debut, 4 * k, hauteurTexte, .bottomLeading)
            texte(courbe.fin, courbe.abscisseFin * k, hauteurTexte, courbe.avecProjection ? .bottom : .bottomTrailing)
            if let bout = courbe.projection {
                texte(courbe.valeurProjection, (bout.x + 9) * k, p(bout).y, .leading)
                texte(courbe.dateProjection, (bout.x + 4) * k, hauteurTexte, .bottom)
            }
        }
        .accessibilityElement(children: .ignore)
    }
}

/// Un chiffre de la période, son évolution, et un petit dessin ; toucher la tuile ouvre l'onglet qui le détaille.
struct TuileResume: View {
    let tuile: ProgresResume.Tuile
    let ouvrir: () -> Void

    /// L'icône de la tuile, d'après l'onglet qu'elle ouvre.
    private var icone: String {
        switch tuile.onglet {
        case "poids": return "scalemass.fill"
        case "nutrition": return "fork.knife"
        case "muscu": return "dumbbell.fill"
        case "activite": return "heart.fill"
        default: return "chart.bar.fill"
        }
    }

    var body: some View {
        Button(action: ouvrir) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    TuileIcone(symbole: icone, taille: 22)
                    Text(tuile.titre)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.gris)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.tertiary)
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(tuile.valeur)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if !tuile.unite.isEmpty {
                        Text(tuile.unite).font(.caption.weight(.semibold)).foregroundStyle(Theme.gris)
                    }
                }
                Text(tuile.evolution)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(TeinteSens.couleur(tuile.sens))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 2)
                mini
            }
            .frame(maxWidth: .infinity, minHeight: 126, alignment: .topLeading)
            .padding(14)
            .carteOlive(18)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Voir le détail")
    }

    @ViewBuilder
    private var mini: some View {
        switch tuile.mini {
        case .rien:
            EmptyView()
        case .courbe(let valeurs):
            MiniCourbe(valeurs: valeurs).frame(height: 30)
        case .jauge(let part):
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.encre.opacity(0.1))
                    Capsule().fill(LinearGradient(colors: Degrade.olive, startPoint: .leading, endPoint: .trailing)).frame(width: g.size.width * CGFloat(part))
                }
            }
            .frame(height: 6)
            .accessibilityHidden(true)
        case .barres(let valeurs, let objectif):
            MiniBarres(valeurs: valeurs, objectif: objectif).frame(height: 30)
        }
    }
}

/// Des barres par semaine (la dernière en plein, les autres atténuées), avec en pointillés l'objectif s'il y en a un.
struct MiniBarres: View {
    let valeurs: [Double]
    let objectif: Double?

    var body: some View {
        Chart {
            ForEach(Array(valeurs.enumerated()), id: \.offset) { rang, v in
                BarMark(x: .value("Semaine", rang), y: .value("Valeur", v), width: .ratio(0.7))
                    .foregroundStyle(Theme.olive.opacity(rang == valeurs.count - 1 ? 1 : 0.4))
                    .cornerRadius(2.5)
            }
            if let objectif {
                RuleMark(y: .value("Objectif", objectif))
                    .foregroundStyle(Theme.encre.opacity(0.45))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
        .chartYScale(domain: 0...max(valeurs.max() ?? 0, objectif ?? 0, 1))
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .accessibilityHidden(true)
    }
}

/// « Bilan de la période » : l'IA analyse la période choisie en haut (nutrition, poids, activité, séances de musculation).
struct SectionAnalysePeriode: View {
    let modele: ModeleProgres
    @Environment(\.ecranDeDemonstration) private var demonstration

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text("Sur la période choisie en haut : nutrition, poids, activité et séances de musculation.")
                    .font(.footnote)
                    .foregroundStyle(Theme.gris)
                Button {
                    Task { await modele.analyser() }
                } label: {
                    Label("Analyser ma période", systemImage: "sparkles")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(BoutonOlive())
                .disabled(modele.analyse == .enCours)
                switch modele.analyse {
                case .repos:
                    EmptyView()
                case .enCours:
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Analyse de la période…").font(.footnote).foregroundStyle(Theme.gris)
                    }
                case .texte(let t):
                    SortieIA(texte: t)
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text("Bilan de la période")
        }
        .id("analyse-periode")
        .accordIA()
        .alerteIA(modele.alerteIA) { modele.oublierAlerteIA() }
        .task {
            // Pour les captures : l'analyse est lancée d'elle-même.
            if demonstration == "analyse-periode" { await modele.analyser() }
        }
    }
}
