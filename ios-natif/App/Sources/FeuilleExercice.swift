import SwiftUI
import Combine
import UIKit
import Charts
import WebKit
import AskesisCoeur

/// Un exercice dont on ouvre la fiche, sur l'onglet voulu.
struct ExerciceOuvert: Identifiable {
    let id: String
    var onglet: OngletFiche = .instructions
}

enum OngletFiche: String, CaseIterable, Identifiable {
    case instructions, resume, historique

    var id: String { rawValue }
    var nom: String {
        switch self {
        case .instructions: return "Instructions"
        case .resume: return "Résumé"
        case .historique: return "Historique"
        }
    }
}

/// La fiche d'un exercice : comment le faire (photos, muscles, consignes), où on en est (chiffres, courbe, records,
/// niveau de force), et toutes les séances où on l'a fait.
struct FeuilleExercice: View {
    let modele: ModeleSeance
    let exercice: String
    @State var onglet: OngletFiche = .instructions
    @Environment(\.dismiss) private var fermer
    @Environment(Application.self) private var application
    @State private var periode: Carnet.Periode = .semestre
    @State private var cochees: Set<String> = Carnet.FicheExercice.mesuresCochees
    @State private var passee: SeancePassee?
    @State private var modifie: ModeleSeance.ExercicePerso?
    /// Monte quand l'exercice vient d'être modifié : la fiche se relit.
    @State private var version = 0
    /// L'historique vient de passer sur un autre exercice : la fiche montre celui-là.
    @State private var ailleurs: String?
    /// Le choix de l'autre exercice : vers lui, ou depuis lui.
    @State private var choix: SensTransfert?
    @State private var transfert: TransfertHistorique?
    @State private var refus: String?

    private enum SensTransfert: String, Identifiable {
        case vers, depuis
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            let _ = version
            Group {
                if let fiche = modele.fiche(ailleurs ?? exercice) {
                    contenu(fiche)
                } else {
                    ContentUnavailableView("Exercice introuvable", systemImage: "questionmark.circle")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Fermer") { fermer() }
                }
            }
        }
        .sheet(item: $passee) { seance in
            FeuilleSeancePassee(detail: seance.detail, supprimer: nil)
        }
        .sheet(item: $modifie, onDismiss: { version += 1 }) { perso in
            FeuilleExercicePerso(modele: modele, exercice: perso)
        }
        .sheet(item: $choix) { sens in
            ChoixExercice(modele: modele, remplace: ailleurs ?? exercice) { autre in
                let ici = ailleurs ?? exercice
                let demande = sens == .vers ? modele.transfert(de: ici, vers: autre) : modele.transfert(de: autre, vers: ici)
                // La fenêtre du choix se ferme d'abord : la question ne s'ouvre pas par-dessus elle.
                Task {
                    try? await Task.sleep(for: .milliseconds(450))
                    switch demande {
                    case .success(let x): transfert = x
                    case .failure(let r): refus = r.texte
                    }
                }
            }
        }
        .alert("Transférer l'historique ?", isPresented: Binding(get: { transfert != nil }, set: { if !$0 { transfert = nil } }), presenting: transfert) { x in
            if let texte = x.boutonProgrammes { Button(texte) { transferer(x, programmes: true) } }
            Button(x.bouton) { transferer(x, programmes: false) }
            Button("Annuler", role: .cancel) {}
        } message: { Text($0.question) }
        .alert("Transfert impossible", isPresented: Binding(get: { refus != nil }, set: { if !$0 { refus = nil } }), presenting: refus) { _ in
            Button("D'accord", role: .cancel) {}
        } message: { Text($0) }
    }

    private func transferer(_ x: TransfertHistorique, programmes: Bool) {
        modele.transferer(x, programmes: programmes)
        // On voit tout de suite les séances à leur nouvelle place.
        ailleurs = x.cible
        onglet = .historique
        version += 1
    }

    private func contenu(_ fiche: Carnet.FicheExercice) -> some View {
        List {
            Section {
                Picker("Partie de la fiche", selection: $onglet) {
                    ForEach(OngletFiche.allCases) { Text($0.nom).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            switch onglet {
            case .instructions: instructions(fiche)
            case .resume: resume(fiche)
            case .historique: historique(fiche)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(fiche.nom)
        .toolbar {
            if fiche.modifiable {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Modifier") { modifie = modele.exercicePerso(fiche.id) }
                }
            }
        }
    }

    // MARK: Instructions

    @ViewBuilder
    private func instructions(_ fiche: Carnet.FicheExercice) -> some View {
        let encre = GestesEncre.existe(fiche.id, nom: fiche.nom)
        if encre {
            // Le bonhomme de l'app fait le geste, sur le fond de l'écran.
            Section {
                GesteEncre(exerciceId: fiche.id, nom: fiche.nom)
                    .frame(height: 300)
                    .frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
        } else if let video = fiche.video, MediasSW.url(video, "mp4") != nil {
            // Bêta : la vidéo de démonstration passe d'abord, avec la mention de sa source.
            Section {
                DemonstrationExercice(video: video, nom: fiche.nom)
                    .listRowInsets(EdgeInsets())
            } footer: {
                Text("Vidéo : SmartWorkout.").font(.caption)
            }
        } else if !fiche.photos.isEmpty {
            Section {
                PhotosExercice(photos: fiche.photos, nom: fiche.nom)
                    .listRowInsets(EdgeInsets())
            } footer: {
                if let provenance = fiche.provenance, let lien = URL(string: provenance.lien) {
                    Link(provenance.texte, destination: lien).font(.caption)
                }
            }
        }
        if !encre && fiche.photos.isEmpty && (fiche.video == nil || MediasSW.url(fiche.video ?? "", "mp4") == nil) {
            // Ni vidéo ni photo : le corps de face et de dos, le muscle principal en vif.
            Section {
                CorpsExercice(groupe: fiche.groupe, secondaires: fiche.groupesSecondaires, femme: application.sexeFeminin)
            } footer: {
                Text(CorpsExercice.legende(fiche.groupe, fiche.groupesSecondaires)).font(.caption)
            }
        }
        Section("Muscles sollicités") {
            Flux(espace: 6) {
                PuceMuscle(nom: fiche.principal, principal: true)
                ForEach(fiche.secondaires, id: \.self) { PuceMuscle(nom: $0, principal: false) }
            }
            .padding(.vertical, 2)
            if let coiffe = fiche.coiffe {
                Text("Coiffe des rotateurs : \(coiffe).").font(.footnote).foregroundStyle(Theme.gris)
            }
            LabeledContent("Matériel", value: fiche.materiel)
        }
        if !fiche.faisceaux.isEmpty {
            Section {
                ForEach(fiche.faisceaux) { ligne in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(ligne.groupe).font(.caption.weight(.semibold)).foregroundStyle(Theme.gris)
                        Flux(espace: 6) {
                            ForEach(ligne.puces) { PuceMuscle(nom: $0.nom, principal: $0.principal) }
                        }
                    }
                    .padding(.vertical, 2)
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("Faisceaux")
            } footer: {
                if fiche.faisceauxEstimes { Text("Estimés d'après le type de mouvement.") }
            }
        }
        if !fiche.consignes.isEmpty {
            Section("Exécution, étape par étape") {
                ForEach(Array(fiche.consignes.enumerated()), id: \.offset) { rang, etape in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text("\(rang + 1)")
                            .font(.footnote.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(Theme.gris)
                            .frame(minWidth: 18, alignment: .trailing)
                        Text(etape).font(.subheadline)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        if fiche.modifiable {
            Section {
                Button {
                    modifie = modele.exercicePerso(fiche.id)
                } label: {
                    Label("Modifier cet exercice (nom, muscles, photo…)", systemImage: "pencil")
                }
            }
        } else if fiche.dUnAutre {
            Section {
                Text(Carnet.FicheExercice.creeParUnAutre).font(.footnote).foregroundStyle(Theme.gris)
            }
        }
    }

    // MARK: Résumé

    @ViewBuilder
    private func resume(_ fiche: Carnet.FicheExercice) -> some View {
        Section {
            HStack(spacing: 10) {
                TuileFiche(titre: "Séances", valeur: String(fiche.seances))
                TuileFiche(titre: "Séries", valeur: String(fiche.series))
                TuileFiche(titre: "Dernière fois", valeur: fiche.derniere)
            }
            .memeHauteur()
            .ligneDeCartes()
        }
        if fiche.seances > 0 {
            Section {
                CourbeExercice(courbe: modele.courbe(fiche.id, periode: periode), mesures: fiche.mesures, periode: $periode, cochees: $cochees)
            } header: {
                Text("Progression")
            } footer: {
                Text("Variation en % depuis la première séance affichée.")
            }
        } else {
            Section {
                Label(Carnet.FicheExercice.sansSeance, systemImage: "chart.bar")
                    .font(.subheadline)
                    .foregroundStyle(Theme.gris)
            }
        }
        Section("Mes records") {
            ForEach(fiche.records) { record in
                HStack(alignment: .firstTextBaseline) {
                    Text(record.titre).font(.subheadline)
                    Spacer(minLength: 12)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(record.valeur).font(.subheadline.weight(.semibold)).monospacedDigit()
                        if let detail = record.detail {
                            Text(detail).font(.caption).foregroundStyle(Theme.gris).monospacedDigit().multilineTextAlignment(.trailing)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        if let jauge = fiche.jauge {
            Section {
                JaugeForce(jauge: jauge)
            } header: {
                Text("Niveau de force")
            } footer: {
                Text("Ton niveau face aux autres pratiquants, d'après ton meilleur 1RM estimé et ton poids de corps.")
            }
        } else if fiche.sansRepere {
            Section("Niveau de force") {
                Text(Carnet.FicheExercice.sansRepereDeForce).font(.footnote).foregroundStyle(Theme.gris)
            }
        }
    }

    // MARK: Historique

    @ViewBuilder
    private func historique(_ fiche: Carnet.FicheExercice) -> some View {
        if fiche.passages.isEmpty {
            Section {
                Text(Carnet.FicheExercice.jamaisPratique).foregroundStyle(Theme.gris)
                Button { choix = .depuis } label: { Label("Reprendre l'historique d'un autre exercice", systemImage: "arrow.left.arrow.right") }
            }
        } else {
            Section {
                Button { choix = .vers } label: { Label("Transférer vers un autre exercice", systemImage: "arrow.left.arrow.right") }
            }
        }
        ForEach(fiche.passages) { passage in
            Section {
                Button {
                    if let d = modele.detail(passage.rang) { passee = SeancePassee(rang: passage.rang, detail: d) }
                } label: {
                    HStack {
                        Text(passage.nom).font(.subheadline.weight(.semibold))
                        Spacer(minLength: 8)
                        Text(passage.date).font(.caption).foregroundStyle(Theme.gris).monospacedDigit()
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Ouvre la séance")
                TableauSeries(colonnes: passage.colonnes, lignes: passage.lignes)
                if let note = passage.note {
                    Text("Note : \(note)").font(.footnote).foregroundStyle(Theme.gris)
                }
            }
        }
    }
}

extension View {
    /// La fiche d'un exercice, ouverte par-dessus l'écran.
    func ficheExercice(_ modele: ModeleSeance, _ ouvert: Binding<ExerciceOuvert?>) -> some View {
        sheet(item: ouvert) { exercice in
            FeuilleExercice(modele: modele, exercice: exercice.id, onglet: exercice.onglet)
        }
    }
}

/// Le tableau des séries d'un exercice dans une séance : la meilleure série ressort.
struct TableauSeries: View {
    let colonnes: [String]
    let lignes: [Carnet.DetailSeance.Ligne]

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
            GridRow {
                ForEach(Array(colonnes.enumerated()), id: \.offset) { _, colonne in
                    Text(colonne).font(.caption).foregroundStyle(Theme.gris)
                }
            }
            ForEach(lignes) { ligne in
                GridRow {
                    ForEach(Array(ligne.cellules.enumerated()), id: \.offset) { rang, cellule in
                        Text(cellule)
                            .font(.subheadline)
                            .fontWeight(ligne.top && rang == 1 ? .bold : .regular)
                            .foregroundStyle(ligne.top && rang == 1 ? Theme.oliveTexte : Theme.encre)
                            .monospacedDigit()
                            .opacity(ligne.fait ? 1 : 0.4)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Un chiffre du résumé : « Séances 12 ».
struct TuileFiche: View {
    let titre: String
    let valeur: String

    var body: some View {
        VStack(spacing: 4) {
            Text(titre).font(.caption).foregroundStyle(Theme.gris).lineLimit(1).minimumScaleFactor(0.7)
            Text(valeur)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 11)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .carteOlive(18)
        .accessibilityElement(children: .combine)
    }
}

/// Un muscle ou un faisceau : celui qui travaille le plus ressort.
struct PuceMuscle: View {
    let nom: String
    let principal: Bool

    var body: some View {
        Text(nom)
            .font(.footnote.weight(principal ? .semibold : .regular))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .foregroundStyle(principal ? Theme.fond : Theme.encre)
            .background(principal ? Theme.encre : Theme.creux, in: Capsule())
            .accessibilityLabel(principal ? "\(nom), principal" : nom)
    }
}

/// Des pastilles posées à la suite, qui passent à la ligne quand la place manque.
struct Flux: Layout {
    var espace: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let largeur = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, hauteur: CGFloat = 0, plusLarge: CGFloat = 0
        for vue in subviews {
            let taille = vue.sizeThatFits(.unspecified)
            if x > 0 && x + taille.width > largeur {
                x = 0
                y += hauteur + espace
                hauteur = 0
            }
            x += taille.width + espace
            hauteur = max(hauteur, taille.height)
            plusLarge = max(plusLarge, x - espace)
        }
        return CGSize(width: largeur.isFinite ? largeur : plusLarge, height: y + hauteur)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, hauteur: CGFloat = 0
        for vue in subviews {
            let taille = vue.sizeThatFits(.unspecified)
            if x > bounds.minX && x + taille.width > bounds.maxX {
                x = bounds.minX
                y += hauteur + espace
                hauteur = 0
            }
            vue.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(taille))
            x += taille.width + espace
            hauteur = max(hauteur, taille.height)
        }
    }
}

// MARK: Photos

/// Les photos d'un exercice : la position de départ et celle d'arrivée, qui alternent — avec un bouton pour arrêter.
struct PhotosExercice: View {
    let photos: [String]
    let nom: String
    @State private var montree = 0
    @State private var enPause = false
    @Environment(\.accessibilityReduceMotion) private var sansMouvement
    private let battement = Timer.publish(every: 0.9, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            ZStack {
                ForEach(Array(photos.prefix(2).enumerated()), id: \.offset) { rang, adresse in
                    PhotoExercice(adresse: adresse)
                        .opacity(rang == montree ? 1 : 0)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 240)
            .background(Color(uiColor: UIColor(hexa: 0x14171D)))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Photos de l'exercice \(nom)")
            if photos.count > 1 {
                Button {
                    enPause.toggle()
                } label: {
                    Image(systemName: enPause ? "play.fill" : "pause.fill")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 36, height: 36)
                        .background(Color.black.opacity(0.45), in: Circle())
                }
                .buttonStyle(.plain)
                .padding(10)
                .accessibilityLabel(enPause ? "Reprendre" : "Pause")
            }
        }
        .onReceive(battement) { _ in
            guard photos.count > 1, !enPause else { return }
            withAnimation(sansMouvement ? nil : .easeInOut(duration: 0.3)) { montree = 1 - montree }
        }
        .onAppear { enPause = sansMouvement }
    }
}

/// Une photo lue en ligne. Les illustrations vectorielles (SVG), que l'iPhone ne sait pas lire comme une image,
/// passent par une petite page.
struct PhotoExercice: View {
    let adresse: String

    var body: some View {
        if let url = URL(string: adresse) {
            if url.pathExtension.lowercased() == "svg" {
                ImageVectorielle(url: url)
            } else {
                AsyncImage(url: url) { etat in
                    switch etat {
                    case .success(let image):
                        image.resizable().scaledToFit()
                    case .failure:
                        Image(systemName: "photo").font(.largeTitle).foregroundStyle(Color.white.opacity(0.4))
                    default:
                        ProgressView().tint(Color.white)
                    }
                }
            }
        }
    }
}

/// Une illustration vectorielle, affichée par le moteur web de l'iPhone : rien d'autre qu'une image, sans script.
struct ImageVectorielle: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let reglages = WKWebViewConfiguration()
        reglages.defaultWebpagePreferences.allowsContentJavaScript = false
        let vue = WKWebView(frame: .zero, configuration: reglages)
        vue.isOpaque = false
        vue.backgroundColor = .clear
        vue.scrollView.backgroundColor = .clear
        vue.scrollView.isScrollEnabled = false
        vue.isUserInteractionEnabled = false
        charger(vue)
        return vue
    }

    func updateUIView(_ vue: WKWebView, context: Context) {}

    private func charger(_ vue: WKWebView) {
        let adresse = url.absoluteString.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "\"", with: "&quot;").replacingOccurrences(of: "<", with: "&lt;")
        let page = "<!doctype html><meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">"
            + "<style>html,body{margin:0;height:100%;background:transparent}img{width:100%;height:100%;object-fit:contain}</style><img src=\"\(adresse)\" alt=\"\">"
        vue.loadHTMLString(page, baseURL: nil)
    }
}

// MARK: Courbe

/// La courbe de progression : la période, les mesures à tracer, et la variation en % de chacune depuis la première
/// séance affichée.
struct CourbeExercice: View {
    let courbe: Carnet.Courbe
    let mesures: [Carnet.FicheExercice.Mesure]
    @Binding var periode: Carnet.Periode
    @Binding var cochees: Set<String>
    /// L'endroit de la courbe qu'on touche, compté en séances.
    @State private var touchee: Double?
    @Environment(\.dynamicTypeSize) private var tailleDuTexte

    /// La séance la plus proche de l'endroit touché.
    private var choisie: Int? {
        guard let touchee else { return nil }
        let rang = Int(touchee.rounded())
        return courbe.dates.indices.contains(rang) ? rang : nil
    }

    /// Les couleurs des mesures : la force en olive, le volume à l'encre, les répétitions en sable foncé.
    static func couleur(_ cle: String) -> Color {
        switch cle {
        case "1rm": return Theme.olive
        case "vol": return Theme.encre
        case "reps": return Theme.lipides
        default: return Theme.gris
        }
    }

    private var tracees: [Carnet.Courbe.Serie] { courbe.series.filter { cochees.contains($0.cle) } }

    /// L'étendue de l'axe : au moins de −1 % à +1 %.
    private var etendue: ClosedRange<Double> {
        let valeurs = tracees.flatMap { $0.points.compactMap { $0 } }
        let bas = min(valeurs.min() ?? 0, -1), haut = max(valeurs.max() ?? 0, 1)
        let marge = (haut - bas) * 0.08
        return (bas - marge)...(haut + marge)
    }

    /// Les séances dont la date s'écrit sous l'axe : six au plus (quatre quand l'iPhone écrit gros), sans qu'elles se touchent.
    private var reperes: [Double] {
        AxeCourbe.reperes(courbe.dates.count, auPlus: tailleDuTexte >= .xLarge ? 4 : 6).map(Double.init)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Période", selection: $periode) {
                ForEach(Carnet.Periode.allCases) { Text($0.nom).tag($0) }
            }
            .pickerStyle(.segmented)
            HStack(spacing: 8) {
                ForEach(mesures) { mesure in
                    bouton(mesure)
                }
            }
            ZStack {
                graphique
                if courbe.dates.isEmpty {
                    Text("Pas de données sur cette période").font(.footnote).foregroundStyle(Theme.gris)
                }
            }
            .frame(height: 210)
        }
        .padding(.vertical, 4)
        .onChange(of: periode) { _, _ in touchee = nil }
    }

    private func bouton(_ mesure: Carnet.FicheExercice.Mesure) -> some View {
        let active = cochees.contains(mesure.cle)
        return Button {
            if active { cochees.remove(mesure.cle) } else { cochees.insert(mesure.cle) }
        } label: {
            HStack(spacing: 6) {
                Circle().fill(CourbeExercice.couleur(mesure.cle)).frame(width: 9, height: 9).opacity(active ? 1 : 0.35)
                Text(mesure.nom).font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .foregroundStyle(active ? Theme.encre : Theme.gris)
            .background(Theme.encre.opacity(active ? 0.1 : 0.04), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private var graphique: some View {
        Chart {
            ForEach(tracees) { serie in
                ForEach(Array(serie.points.enumerated()), id: \.offset) { rang, point in
                    if let point {
                        LineMark(x: .value("Séance", Double(rang)), y: .value("Variation", point), series: .value("Mesure", serie.nom))
                            .foregroundStyle(CourbeExercice.couleur(serie.cle))
                            .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                            .interpolationMethod(.monotone)
                        PointMark(x: .value("Séance", Double(rang)), y: .value("Variation", point))
                            .foregroundStyle(CourbeExercice.couleur(serie.cle))
                            .symbolSize(courbe.dates.count > 1 ? 28 : 70)
                    }
                }
            }
            if let choisie {
                RuleMark(x: .value("Séance", Double(choisie)))
                    .foregroundStyle(Theme.gris.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(position: .overlay, alignment: .top, spacing: 0, overflowResolution: .init(x: .fit(to: .plot), y: .fit(to: .plot))) {
                        bulle(choisie).fixedSize()
                    }
            }
        }
        .chartXScale(domain: -0.3...(Double(max(courbe.dates.count - 1, 1)) + 0.3))
        .chartYScale(domain: etendue)
        .chartXAxis {
            AxisMarks(values: reperes) { valeur in
                // La première date part du bord gauche, la dernière finit au bord droit : aucune n'est coupée.
                let rang = Int((valeur.as(Double.self) ?? 0).rounded())
                AxisValueLabel(anchor: rang == 0 ? .topLeading : rang >= courbe.dates.count - 1 ? .topTrailing : .top) {
                    if courbe.dates.indices.contains(rang) {
                        Text(courbe.dates[rang]).font(.caption2)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { valeur in
                AxisGridLine()
                AxisValueLabel {
                    if let v = valeur.as(Double.self) {
                        Text(Carnet.variation(v)).font(.caption2).monospacedDigit()
                    }
                }
            }
        }
        .chartLegend(.hidden)
        .toucherUnJour($touchee, nombre: courbe.dates.count)
    }

    /// Ce que vaut chaque mesure à la séance touchée.
    private func bulle(_ rang: Int) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(courbe.dates[rang]).font(.caption2.weight(.semibold)).foregroundStyle(Theme.gris)
            ForEach(tracees) { serie in
                if let point = serie.points[rang] {
                    HStack(spacing: 6) {
                        Circle().fill(CourbeExercice.couleur(serie.cle)).frame(width: 7, height: 7)
                        Text(serie.nom).font(.caption2)
                        Text(Carnet.variation(point)).font(.caption2.weight(.semibold)).monospacedDigit()
                    }
                }
            }
        }
        .padding(8)
        .carteOlive(10)
        .shadow(color: Color.black.opacity(0.12), radius: 6, y: 2)
    }
}

// MARK: Niveau de force

/// La jauge du niveau de force : cinq paliers, de Débutant à Élite, et le repère de la personne.
struct JaugeForce: View {
    let jauge: Carnet.Jauge

    /// Du sable à l'olive profond, de Débutant à Élite (en sombre, de plus en plus clair) ; un texte `surOlive` se lit dessus.
    static func couleur(_ rang: Int) -> Color {
        let teintes: [(UInt32, UInt32)] = [(0x7D7263, 0x978C7D), (0x76733C, 0xABA766), (0x697C30, 0xB4C66A), (0x50632A, 0xCFDD92), (0x333F17, 0xEDF2D0)]
        let t = teintes[min(max(rang, 0), teintes.count - 1)]
        return Theme.couleur(clair: t.0, sombre: t.1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { place in
                ZStack(alignment: .leading) {
                    HStack(spacing: 3) {
                        ForEach(0..<5, id: \.self) { rang in
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(JaugeForce.couleur(rang))
                        }
                    }
                    .frame(height: 10)
                    if let position = jauge.position {
                        Circle()
                            .fill(Theme.encre)
                            .overlay(Circle().stroke(Theme.carte, lineWidth: 3))
                            .frame(width: 18, height: 18)
                            .offset(x: min(max(place.size.width * CGFloat(position) / 100 - 9, 0), max(place.size.width - 18, 0)))
                    }
                }
                .frame(height: 18)
            }
            .frame(height: 18)
            .accessibilityHidden(true)
            HStack(alignment: .top, spacing: 3) {
                ForEach(Array(jauge.paliers.enumerated()), id: \.offset) { rang, palier in
                    VStack(spacing: 1) {
                        Text(palier.nom)
                            .font(.caption2.weight(rang == jauge.rang ? .bold : .medium))
                            .foregroundStyle(rang == jauge.rang ? Theme.encre : Theme.gris)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(palier.charge).font(.caption2).foregroundStyle(Theme.gris).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            if let titre = jauge.titre {
                Text(titre).font(.subheadline.weight(.semibold))
            }
            Text(jauge.note).font(.footnote).foregroundStyle(Theme.gris)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
