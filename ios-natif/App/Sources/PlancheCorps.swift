import SwiftUI
import UIKit
import AskesisCoeur

/// Le corps, face et dos, posé sur le fond de l'écran, et autour le nom de quelques muscles, chacun relié au sien comme sur une
/// planche d'anatomie : ses séries sur 7 jours, et combien il en faut pour la zone idéale (« 8/16 ») ou la coche quand il y est ; en
/// rouge au-delà de ce qu'il récupère. Les autres muscles se voient à leur couleur. (La séance en cours, « Ta semaine ».)
struct PlancheCorps: View {
    let planche: PlancheMuscles
    let femme: Bool
    /// La zone de chaque muscle travaillé : sa couleur sur le corps.
    let zones: [String: String]
    /// Ce qu'un toucher ouvre, pour VoiceOver.
    let aide: String
    /// Le muscle touché ; `nil` : le corps, ou « + 3 autres ».
    let toucher: (String?) -> Void
    @Environment(\.colorScheme) private var schema

    /// Un des deux dessins, l'écart entre eux, et la ligne « FACE », « DOS » dessous.
    private static let figure = CGSize(width: 74, height: 153)
    private static let ecart: CGFloat = 2, pied: CGFloat = 157
    private static let largeurCorps = 2 * figure.width + ecart
    static let hauteur: CGFloat = 171
    /// Le trait tourne juste à côté du corps, à cette distance.
    private static let coude: CGFloat = 3
    private static let police = UIFont.systemFont(ofSize: 14, weight: .semibold)

    private var couleurs: [String: UIColor] {
        zones.compactMapValues { TeintesZones.uiCouleur($0, sombre: schema == .dark) }
    }

    var body: some View {
        GeometryReader { g in
            let bord = (g.size.width - Self.largeurCorps) / 2
            // Entre le nom et le corps, il reste toujours un bout de trait.
            let place = max(40, bord - Self.coude - 17)
            let poses = poser(planche.gauche, .face, bord: bord, place: place) + poser(planche.droite, .dos, bord: bord, place: place)
            ZStack(alignment: .topLeading) {
                Button { toucher(nil) } label: { corps }
                    .buttonStyle(.pose)
                    .accessibilityLabel("Corps vu de face et de dos, chaque muscle dans la couleur de sa zone")
                    .accessibilityHint(aide)
                    .offset(x: bord)
                traits(poses, largeur: g.size.width).allowsHitTesting(false).accessibilityHidden(true)
                ForEach(poses) { p in
                    Button { toucher(p.id) } label: { etiquette(p, place: place) }
                        .buttonStyle(.pose)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(p.nom.lu)
                        .accessibilityHint(aide)
                        .accessibilityAddTraits(.isButton)
                        .offset(x: p.aGauche ? 0 : g.size.width - place, y: p.y - 11)
                }
                if !planche.estVide {
                    mention("Sur 7 jours").accessibilityHidden(true).offset(y: Self.pied)
                    if planche.autres > 0 {
                        Button { toucher(nil) } label: {
                            mention("+ \(planche.autres) autre\(planche.autres > 1 ? "s" : "")").toucherLarge(14)
                        }
                        .buttonStyle(.pose)
                        .accessibilityLabel("\(planche.autres) autre\(planche.autres > 1 ? "s" : "") muscle\(planche.autres > 1 ? "s" : "")")
                        .accessibilityHint(aide)
                        .frame(width: g.size.width, alignment: .trailing)
                        .offset(y: Self.pied)
                    }
                }
            }
        }
        .frame(height: Self.hauteur)
        .animation(.snappy, value: planche)
        .accessibilityElement(children: .contain)
    }

    private var corps: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Self.ecart) {
                FigureMannequin(femme: femme, vue: .face, couleurs: couleurs).frame(width: Self.figure.width, height: Self.figure.height)
                FigureMannequin(femme: femme, vue: .dos, couleurs: couleurs).frame(width: Self.figure.width, height: Self.figure.height)
            }
            HStack(spacing: Self.ecart) {
                Text("FACE").frame(width: Self.figure.width)
                Text("DOS").frame(width: Self.figure.width)
            }
            .font(.system(size: 11, weight: .bold))
            .tracking(1)
            .foregroundStyle(Theme.gris)
            .frame(height: Self.hauteur - Self.figure.height, alignment: .bottom)
        }
        .contentShape(Rectangle())
    }

    private func mention(_ texte: String) -> some View {
        Text(texte.uppercased())
            .font(.system(size: 10, weight: .bold))
            .tracking(1)
            .foregroundStyle(Theme.gris)
            .lineLimit(1)
            .frame(height: Self.hauteur - Self.pied, alignment: .bottom)
    }

    // MARK: Les noms

    /// Un nom à sa place : la hauteur de sa première ligne, et son trait, du bout du mot au muscle.
    private struct Pose: Identifiable {
        let nom: PlancheMuscles.Nom
        let aGauche: Bool
        let y: CGFloat
        let debut: CGFloat, coude: CGFloat
        let muscle: CGPoint
        var id: String { nom.groupe }
    }

    private func poser(_ noms: [PlancheMuscles.Nom], _ vue: Mannequin.Vue, bord: CGFloat, place: CGFloat) -> [Pose] {
        guard let cadre = Mannequin.planche(femme: femme)?.cadres[vue] else { return [] }
        // Le dessin entier dans son rectangle, centré, comme `RenduMannequin`.
        let l = CGFloat(cadre.largeur), h = CGFloat(cadre.hauteur)
        let s = min(Self.figure.width / l, Self.figure.height / h)
        let x0 = bord + (vue == .dos ? Self.figure.width + Self.ecart : 0) + (Self.figure.width - l * s) / 2
        let y0 = (Self.figure.height - h * s) / 2
        let muscles = noms.map { n in CGPoint(x: x0 + CGFloat(n.x - cadre.x) * s, y: y0 + CGFloat(n.y - cadre.y) * s) }
        let hauteurs = Self.repartir(muscles.map(\.y))
        let largeur = 2 * bord + Self.largeurCorps, aGauche = vue == .face
        return noms.indices.map { i in
            let mot = min(place, ceil((noms[i].nom as NSString).size(withAttributes: [.font: Self.police]).width)) + 7
            return Pose(nom: noms[i], aGauche: aGauche, y: hauteurs[i], debut: aGauche ? mot : largeur - mot,
                        coude: aGauche ? bord - Self.coude : largeur - bord + Self.coude, muscle: muscles[i])
        }
    }

    /// La hauteur de chaque nom : un peu au-dessus de son muscle, assez loin des autres, et tous au-dessus du bas de la planche.
    private static func repartir(_ muscles: [CGFloat]) -> [CGFloat] {
        guard !muscles.isEmpty else { return [] }
        let haut: CGFloat = 14, bas: CGFloat = 112, n = CGFloat(muscles.count - 1)
        let pas = n > 0 ? min(64, (bas - haut) / n) : 0
        var y = min(max(muscles[0] - 14, haut), bas - n * pas)
        return muscles.indices.map { i in
            if i > 0 { y = min(max(y + pas, muscles[i] - 14), bas - (n - CGFloat(i)) * pas) }
            return y
        }
    }

    private func etiquette(_ p: Pose, place: CGFloat) -> some View {
        let n = p.nom, bord: Alignment = p.aGauche ? .leading : .trailing
        return VStack(alignment: p.aGauche ? .leading : .trailing, spacing: 0) {
            Text(n.nom)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.encre)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(height: 20)
            HStack(alignment: n.etat.enChemin ? .firstTextBaseline : .center, spacing: n.etat.enChemin ? 1 : 5) {
                Text(n.series)
                    .font(.system(size: 21, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(TeintesZones.texte(n.zone))
                    .contentTransition(.numericText())
                switch n.etat {
                case .avant(let but):
                    Text("/" + but).font(.system(size: 13, weight: .medium)).monospacedDigit().foregroundStyle(Theme.gris)
                case .dedans:
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 15, weight: .bold)).foregroundStyle(TeintesZones.texte(n.zone))
                case .trop:
                    Image(systemName: "exclamationmark.circle.fill").font(.system(size: 15, weight: .bold)).foregroundStyle(TeintesZones.texte(n.zone))
                }
            }
            .frame(height: 26)
        }
        .frame(width: place, alignment: bord)
        .contentShape(Rectangle())
    }

    /// Les traits, en encre sur un liseré du fond : ils se lisent aussi en passant sur le corps.
    private func traits(_ poses: [Pose], largeur: CGFloat) -> some View {
        let lignes = Path { chemin in
            for p in poses {
                chemin.move(to: CGPoint(x: p.debut, y: p.y))
                chemin.addLine(to: CGPoint(x: p.coude, y: p.y))
                chemin.addLine(to: p.muscle)
            }
        }
        func points(_ r: CGFloat) -> Path {
            Path { chemin in for p in poses { chemin.addEllipse(in: CGRect(x: p.muscle.x - r, y: p.muscle.y - r, width: 2 * r, height: 2 * r)) } }
        }
        return ZStack {
            lignes.stroke(Theme.fond, style: StrokeStyle(lineWidth: 3.6, lineCap: .round, lineJoin: .round))
            lignes.stroke(Theme.encre, style: StrokeStyle(lineWidth: 1.1, lineCap: .round, lineJoin: .round))
            points(3.6).fill(Theme.fond)
            points(2.4).fill(Theme.encre)
        }
        .frame(width: largeur, height: Self.hauteur)
    }
}

private extension PlancheMuscles.Nom.Etat {
    /// La zone idéale est encore devant.
    var enChemin: Bool { if case .avant = self { return true } else { return false } }
}

/// Le corps de la séance en cours : chaque série cochée colore le muscle travaillé dans la couleur de sa zone et fait monter son
/// chiffre ; au-delà de dix séries d'un muscle dans la séance, un avertissement (`renderCorpsSession`). Un toucher ouvre la liste.
struct CorpsDeLaSeance: View {
    let corps: Entrainement.CorpsEnCours
    let femme: Bool
    @State private var liste: MuscleOuvert?

    /// La liste ouverte, sur un muscle ou du début.
    private struct MuscleOuvert: Identifiable {
        let groupe: String?
        var id: String { groupe ?? "" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let alerte = corps.alerte {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.attention)
                    Text(alerte).font(.footnote).fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.attention.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityElement(children: .combine)
            }
            PlancheCorps(planche: corps.planche, femme: femme, zones: corps.zones, aide: "Ouvre la liste de tes muscles") { liste = MuscleOuvert(groupe: $0) }
            if corps.planche.estVide {
                Text("Coche une série : le muscle travaillé se colore.")
                    .font(.footnote)
                    .foregroundStyle(Theme.gris)
                    .frame(maxWidth: .infinity)
            }
        }
        .sheet(item: $liste) { FeuilleMuscles(corps: corps, depart: $0.groupe) }
    }
}

/// Les séries de chaque muscle sur 7 jours, ceux de la séance puis les autres : sa zone, et ce qu'il lui manque en une phrase.
private struct FeuilleMuscles: View {
    let corps: Entrainement.CorpsEnCours
    /// Le muscle touché : la liste s'ouvre sur lui.
    let depart: String?
    @Environment(\.dismiss) private var fermer

    var body: some View {
        NavigationStack {
            ScrollViewReader { defilement in
                List {
                    if !corps.cadrans.isEmpty {
                        Section("Dans ta séance") { ForEach(corps.cadrans) { ligne($0) } }
                    }
                    if !corps.autres.isEmpty {
                        Section("Tes autres muscles") { ForEach(corps.autres) { ligne($0) } }
                    }
                    if corps.cadrans.isEmpty && corps.autres.isEmpty {
                        Text("Coche une série : le muscle travaillé se colore.").font(.subheadline).foregroundStyle(Theme.gris)
                    }
                }
                .task {
                    guard let depart else { return }
                    try? await Task.sleep(for: .milliseconds(50))
                    defilement.scrollTo(depart, anchor: .top)
                }
            }
            .navigationTitle("Tes muscles sur 7 jours")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { fermer() } } }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Theme.fond)
    }

    private func ligne(_ c: Entrainement.CorpsEnCours.Cadran) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle().fill(TeintesZones.fond(c.zone)).frame(width: 11, height: 11)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(c.nom).font(.body.weight(.semibold))
                    Spacer(minLength: 0)
                    Text("\(c.texteSemaine) série\(c.semaine >= 2 ? "s" : "")").monospacedDigit().foregroundStyle(Theme.encre)
                }
                Text(c.zoneCourt + (c.texteAujourdHui.isEmpty ? "" : " · \(c.texteAujourdHui)"))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(TeintesZones.texte(c.zone))
                Text(c.phrase).font(.footnote).foregroundStyle(Theme.gris).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
        .id(c.groupe)
        .accessibilityElement(children: .combine)
    }
}
