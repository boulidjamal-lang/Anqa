import SwiftUI
import Charts
import AskesisCoeur

/// Progrès › Résumé : la période en une phrase, quatre chiffres, la maintenance réelle, ce qui a bougé, la régularité.
struct SectionsResume: View {
    let resume: ProgresResume
    /// Une action proposée sous la phrase : fixer un poids visé, ou se peser.
    let agir: (ProgresResume.Action) -> Void
    /// Ouvre l'onglet d'une tuile (« poids », « nutrition », « muscu », « activite »).
    let ouvrir: (String) -> Void
    /// Ouvre l'explication de la maintenance réelle.
    var expliquer: (ExplicationMaintenance) -> Void = { _ in }

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                // Olive résume la période (la phrase reste celle de l'appli web, mot pour mot).
                HStack(alignment: .center, spacing: 10) {
                    Olive(humeur: .joyeuse, taille: 40, immobile: true)
                    Text(resume.titre)
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundStyle(Pastel.lavande.texte)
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
                    puce(resume.force, "force (1RM est.)", .menthe)
                    puce(resume.joursDansLaCible, "jours dans la cible", .beurre)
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
                        .foregroundStyle(.secondary)
                    Text(resume.maintenance.valeur)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(resume.maintenance.texte)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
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
                                .foregroundStyle(.secondary)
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
                    Text(resume.serieSuite).font(.footnote).foregroundStyle(.secondary)
                }
            }
            CalendrierRegularite(jours: resume.calendrier)
                .padding(.vertical, 4)
            HStack(spacing: 14) {
                legende(Theme.accent, resume.legendeRepas)
                legende(Theme.lipides, resume.legendeSeance)
                legende(Theme.creux, ProgresResume.legendeRien)
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
            if !resume.noteCalendrier.isEmpty {
                Text(resume.noteCalendrier)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// Sous la phrase : la projection, ou une invitation dont le début est un bouton.
    @ViewBuilder
    private var sous: some View {
        if let action = resume.action {
            (Text(resume.texteAction).foregroundColor(Theme.accent).fontWeight(.semibold) + Text(resume.sous))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .onTapGesture { agir(action) }
                .accessibilityAddTraits(.isButton)
        } else {
            Text(resume.sous)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func puce(_ valeur: String, _ nom: String, _ pastel: Pastel) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(valeur).font(.system(size: 20, weight: .heavy, design: .rounded)).monospacedDigit().foregroundStyle(Theme.encre)
            Text(nom).font(.caption.weight(.bold)).foregroundStyle(pastel.texte)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .tuilePastel(pastel, rayon: 16)
        .accessibilityElement(children: .combine)
    }

    private func legende(_ couleur: Color, _ texte: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2, style: .continuous).fill(couleur).frame(width: 10, height: 10)
            Text(texte)
        }
    }
}

/// La couleur d'un fait.
enum TeinteFait {
    static func couleur(_ teinte: String) -> Color {
        switch teinte {
        case "or": return Theme.glucides
        case "violet": return Theme.lipides
        case "rouge": return Theme.alerte
        case "vert": return Theme.accent
        case "orange": return Theme.glucides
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
            // La tendance à la couleur de l'onglet ; la projection reste verte (l'objectif).
            let encre = Theme.progres
            for pt in courbe.pesees {
                contexte.fill(Path(ellipseIn: CGRect(x: p(pt).x - 2.4 * k, y: p(pt).y - 2.4 * k, width: 4.8 * k, height: 4.8 * k)), with: .color(Theme.progres.opacity(0.45)))
            }
            var ligne = Path()
            for (rang, pt) in courbe.tendance.enumerated() { if rang == 0 { ligne.move(to: p(pt)) } else { ligne.addLine(to: p(pt)) } }
            contexte.stroke(ligne, with: .color(encre), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            if let bout = courbe.projection {
                var tirets = Path()
                tirets.move(to: p(courbe.derniere))
                tirets.addLine(to: p(bout))
                contexte.stroke(tirets, with: .color(Theme.accent), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 4]))
                contexte.stroke(Path(ellipseIn: CGRect(x: p(bout).x - 4 * k, y: p(bout).y - 4 * k, width: 8 * k, height: 8 * k)), with: .color(Theme.accent), lineWidth: 2)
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
    private var icone: (symbole: String, couleurs: [Color]) {
        switch tuile.onglet {
        case "poids": return ("scalemass.fill", Degrade.bleu)
        case "nutrition": return ("fork.knife", Degrade.vert)
        case "muscu": return ("dumbbell.fill", Degrade.indigo)
        case "activite": return ("heart.fill", Degrade.orange)
        default: return ("chart.bar.fill", Degrade.gris)
        }
    }

    var body: some View {
        Button(action: ouvrir) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    TuileIcone(symbole: icone.symbole, couleurs: icone.couleurs, taille: 22)
                    Text(tuile.titre)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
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
                        Text(tuile.unite).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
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
                    Capsule().fill(LinearGradient(colors: Degrade.bleu, startPoint: .leading, endPoint: .trailing)).frame(width: g.size.width * CGFloat(part))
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
                    .foregroundStyle(Theme.progres.opacity(rang == valeurs.count - 1 ? 1 : 0.4))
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

/// Les 35 derniers jours : un carré par jour, coloré si des repas ont été notés, marqué si une séance a eu lieu.
struct CalendrierRegularite: View {
    let jours: [ProgresResume.Jour]

    var body: some View {
        let colonnes = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)
        LazyVGrid(columns: colonnes, spacing: 5) {
            ForEach(jours) { jour in
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(jour.repas ? Theme.accent : jour.seance ? Theme.lipides : Theme.encre.opacity(0.1))
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        if jour.repas && jour.seance {
                            Circle().fill(Theme.lipides).padding(7)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(jour.texte)
            }
        }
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
                    .foregroundStyle(.secondary)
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
                        Text("Analyse de la période…").font(.footnote).foregroundStyle(.secondary)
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
