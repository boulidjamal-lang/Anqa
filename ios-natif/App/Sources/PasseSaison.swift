import SwiftUI
import AskesisCoeur

/// Le symbole d'un défi de la semaine (le web en tire l'icône de son jeu).
private func symboleDefi(_ cle: String) -> String {
    switch cle {
    case "muscu": return "dumbbell.fill"
    case "journees": return "book.closed.fill"
    case "cardio": return "figure.run"
    case "eau": return "drop.fill"
    default: return "scalemass.fill"
    }
}

private func nombreFr(_ n: Int) -> String { JSONValeur.nombreFr(Double(n), decimales: 0) }

/// Le palier de la saison dans son rond d'encre, en haut de Jour ; l'anneau autour se remplit jusqu'au palier suivant.
struct RondPalier: View {
    static let taille: CGFloat = 44
    let passe: PasseSaison

    var body: some View {
        ZStack {
            Circle().stroke(Theme.creux, lineWidth: 4).padding(2)
            Circle()
                .trim(from: 0, to: min(1, Double(passe.pourcentage) / 100))
                .stroke(Theme.olive, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(2)
                .opacity(passe.pourcentage > 0 ? 1 : 0)
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: passe.pourcentage)
            Text("\(passe.palier)")
                .font(.system(size: 16, weight: .black, design: .rounded))
                .foregroundStyle(Theme.fond)
                .monospacedDigit()
                .frame(width: 32, height: 32)
                .background(Theme.encre, in: Circle())
        }
        .frame(width: Self.taille, height: Self.taille)
        .contentShape(Circle())
    }
}

/// Les trois défis de la semaine, en haut de Jour : un anneau et, à côté, son compte ; relevé, il est plein et coché. Rangés, ils sont dans
/// le palier, à leur gauche : ils y rentrent l'un après l'autre (le plus proche d'abord) et en ressortent de même, le plus loin
/// d'abord. Toucher un défi ouvre son détail.
struct DefisEnLigne: View {
    let defis: [DefiSemaine]
    /// À leur place ; sinon rangés dans le palier.
    let sortis: Bool
    let ouvrir: (DefiSemaine) -> Void
    @Environment(\.accessibilityReduceMotion) private var sansMouvement
    @State private var largeur: CGFloat = 0
    /// À leur place ou en chemin. Une fois rentrés, ils ne sont plus là du tout : VoiceOver les trouvait encore sous le palier.
    @State private var presents: Bool
    /// Ce qui s'anime : leur place, ou le palier. Suit `sortis`, dès qu'ils sont de retour à l'écran.
    @State private var places: Bool

    init(defis: [DefiSemaine], sortis: Bool, ouvrir: @escaping (DefiSemaine) -> Void) {
        self.defis = defis
        self.sortis = sortis
        self.ouvrir = ouvrir
        _presents = State(initialValue: sortis)
        _places = State(initialValue: sortis)
    }

    /// L'anneau d'un défi, au bord gauche de sa place.
    private static let anneau: CGFloat = 32
    /// Le milieu du palier, vu du bord gauche de la rangée : l'écart de l'en-tête et la moitié du palier.
    static let palier: CGFloat = -(SalutDemarrage.ecart + RondPalier.taille / 2)
    /// Le temps entre deux défis, et celui que met le premier à rentrer.
    static let cadence = 0.09, trajet = 0.34
    /// Le temps que le dernier soit rentré.
    static func duree(_ nombre: Int) -> Double { trajet + cadence * Double(max(0, nombre - 1)) + 0.12 }

    var body: some View {
        let place = largeur / CGFloat(max(1, defis.count))
        HStack(spacing: 0) {
            if presents {
                ForEach(Array(defis.enumerated()), id: \.element.id) { rang, d in
                    Button { ouvrir(d) } label: { anneau(d).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle()) }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Défi de la semaine : \(d.court), \(d.fait) sur \(d.but)")
                        .accessibilityHint("Ouvre son détail")
                        .accessibilityAddTraits(.isButton)
                        .modifier(Rangement(sorti: places, attente: Self.cadence * Double(places ? defis.count - 1 - rang : rang),
                                            dx: Self.palier - place * CGFloat(rang) - Self.anneau / 2, milieu: Self.anneau / 2 / max(1, place), sansMouvement: sansMouvement))
                        // De retour sous le palier, ils en sortent aussitôt.
                        .onAppear { places = sortis }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { largeur = $0 }
        .allowsHitTesting(sortis)
        .onChange(of: sortis) { _, oui in
            if oui && !presents { presents = true } else { places = oui }
        }
        .task(id: sortis) {
            guard !sortis else { return }
            try? await Task.sleep(for: .seconds(Self.duree(defis.count)))
            if !Task.isCancelled { presents = false }
        }
    }

    /// Le chemin d'un défi jusqu'au palier : il rétrécit vers le milieu de son anneau, file derrière le palier et ne disparaît qu'une
    /// fois dessous. Mouvements réduits : il s'efface sur place.
    private struct Rangement: ViewModifier {
        let sorti: Bool
        let attente: Double
        let dx: CGFloat
        /// Le milieu de son anneau, dans sa place (0 : le bord gauche).
        let milieu: CGFloat
        let sansMouvement: Bool

        func body(content: Content) -> some View {
            let range = !sorti && !sansMouvement
            content
                .opacity(sorti ? 1 : 0)
                .animation(sansMouvement ? .easeInOut(duration: 0.25) : .linear(duration: 0.06).delay(sorti ? attente : attente + DefisEnLigne.trajet), value: sorti)
                .scaleEffect(range ? 0.25 : 1, anchor: UnitPoint(x: milieu, y: 0.5))
                .offset(x: range ? dx : 0)
                .animation((sorti ? Animation.spring(response: 0.48, dampingFraction: 0.68) : .easeIn(duration: DefisEnLigne.trajet)).delay(attente), value: sorti)
        }
    }

    private func anneau(_ d: DefiSemaine) -> some View {
        HStack(spacing: 4) {
            ZStack {
                Circle().stroke(Theme.creux, lineWidth: 3.5).padding(2)
                Circle()
                    .trim(from: 0, to: d.but > 0 ? min(1, Double(d.fait) / Double(d.but)) : 0)
                    .stroke(Theme.olive, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(2)
                    .opacity(d.fait > 0 ? 1 : 0)
                    .animation(.spring(response: 0.6, dampingFraction: 0.8), value: d.fait)
                Image(systemName: d.ok ? "checkmark" : symboleDefi(d.cle))
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(d.ok ? Theme.oliveTexte : Theme.encre)
            }
            .frame(width: Self.anneau, height: Self.anneau)
            (Text("\(d.fait)").foregroundStyle(d.ok ? Theme.oliveTexte : Theme.encre) + Text(" / \(d.but)").foregroundStyle(Theme.gris))
                .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}

/// Le passe de saison : le palier, l'XP, tes badges, la piste des 50 paliers, les défis de la semaine, les bilans. Ouvert depuis un
/// défi, les défis passent en premier et le sien ressort.
struct FeuillePasseSaison: View {
    let modele: ModeleSaison
    /// Le défi touché, en haut de Jour.
    var defi: String? = nil
    @Environment(\.dismiss) private var fermer
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var bilan: BilanOuvert?
    @State private var badgesOuverts = false

    private struct BilanOuvert: Identifiable {
        let id = UUID()
        let bilan: BilanSaison
    }

    var body: some View {
        let p = modele.passe
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if defi != nil, let defis = p.semaine { defisDeLaSemaine(defis) }
                    entete(p)
                    lienBadges
                    piste(p)
                    if defi == nil, let defis = p.semaine { defisDeLaSemaine(defis) }
                    bilans
                    Text("+\(PasseSaisonRegles.gainMuscu) XP par séance de muscu, +\(PasseSaisonRegles.gainCardio) par cardio, +\(PasseSaisonRegles.gainRecord) par record, +\(PasseSaisonRegles.gainJournee) par journée notée, +\(PasseSaisonRegles.gainEau) pour l'eau atteinte, +\(PasseSaisonRegles.gainPesee) par pesée, +\(PasseSaisonRegles.gainDefiSemaine) par défi de la semaine. Deux séances par jour comptent au plus, trois records. Chaque saison dure deux mois : les paliers repartent de zéro, les récompenses restent.")
                        .font(.footnote)
                        .foregroundStyle(Theme.gris)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16)
            }
            .background(Theme.fond)
            .navigationTitle("Passe de saison")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { fermer() }.fontWeight(.semibold) } }
            .sheet(item: $bilan) { o in FeuilleBilanSaison(bilan: o.bilan, nouvelle: false) }
            .sheet(isPresented: $badgesOuverts) { FeuillePalierBadges(depuisLePasse: true) }
            .task { if demonstration == "bilan-saison", let b = modele.bilan(p.saison) { bilan = BilanOuvert(bilan: b) } }
        }
    }

    private func entete(_ p: PasseSaison) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Palier").font(.caption.weight(.semibold)).opacity(0.85)
                    Text("\(p.palier)").font(.system(size: 52, weight: .heavy, design: .rounded)).monospacedDigit()
                    Text("sur \(PasseSaisonRegles.paliers)").font(.caption).opacity(0.85)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Saison \(p.saison.nom)").font(.headline)
                    Text("\(nombreFr(p.xp)) XP").font(.title3.weight(.bold)).monospacedDigit()
                    Text(p.reste > 1 ? "fin dans \(p.reste) j" : "dernier jour").font(.caption).opacity(0.9)
                }
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.creux)
                    Capsule().fill(Theme.olive).frame(width: max(8, g.size.width * Double(p.pourcentage) / 100))
                }
            }
            .frame(height: 10)
            Text(p.palier >= PasseSaisonRegles.paliers
                 ? "Dernier palier atteint : bravo !"
                 : "Encore \(nombreFr(p.xpAvantSuivant)) XP pour le palier \(p.palier + 1)" + (p.prochaineRecompense.map { " · \($0.nom) au palier \($0.palier)" } ?? ""))
                .font(.footnote)
                .opacity(0.95)
        }
        .foregroundStyle(Theme.encre)
        .padding(18)
        .carteOlive(26)
        .accessibilityElement(children: .combine)
    }

    /// Les badges : en haut de Jour, toucher le palier montre les défis ; c'est d'ici qu'on les ouvre.
    private var lienBadges: some View {
        Button { badgesOuverts = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "medal.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.encre)
                    .frame(width: 34, height: 34)
                    .background(Theme.creux, in: Circle())
                Text("Tes badges").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.encre)
                Spacer()
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .padding(16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .carteOlive(22)
    }

    /// Les 50 paliers : ceux atteints pleins, le prochain cerclé, les récompenses marquées.
    private func piste(_ p: PasseSaison) -> some View {
        let colonnes = Array(repeating: GridItem(.flexible(), spacing: 5), count: 10)
        return VStack(alignment: .leading, spacing: 8) {
            Text("Les \(PasseSaisonRegles.paliers) paliers").font(.subheadline.weight(.semibold))
            LazyVGrid(columns: colonnes, spacing: 5) {
                ForEach(1...PasseSaisonRegles.paliers, id: \.self) { n in
                    let r = PasseSaisonRegles.recompenses.first { $0.palier == n }
                    ZStack {
                        Circle().fill(n <= p.palier ? Theme.oliveTexte : Theme.creux)
                        if n == p.palier + 1 { Circle().stroke(Theme.oliveTexte, lineWidth: 2) }
                        if let r {
                            Image(systemName: r.sorte == .badge ? "trophy.fill" : "circle.hexagongrid.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(n <= p.palier ? Theme.surOlive : Theme.gris)
                        } else {
                            Text("\(n)").font(.system(size: 10, weight: .semibold)).monospacedDigit()
                                .foregroundStyle(n <= p.palier ? Theme.surOlive : Theme.gris)
                        }
                    }
                    .aspectRatio(1, contentMode: .fit)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Palier \(n)\(r.map { " : " + $0.nom } ?? "")\(n <= p.palier ? ", atteint" : "")")
                }
            }
            Text(PasseSaisonRegles.recompenses.map { "\($0.palier) : \($0.nom.replacingOccurrences(of: "Cadre ", with: "cadre ").replacingOccurrences(of: "Badge ", with: "badge "))" }.joined(separator: " · "))
                .font(.caption2)
                .foregroundStyle(Theme.gris)
        }
        .padding(16)
        .carteOlive(22)
    }

    private func defisDeLaSemaine(_ defis: [DefiSemaine]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Défis de la semaine").font(.subheadline.weight(.semibold))
                Spacer()
                Text("+\(PasseSaisonRegles.gainDefiSemaine) XP chacun").font(.caption).foregroundStyle(Theme.gris)
            }
            ForEach(defis) { d in
                HStack(spacing: 12) {
                    Image(systemName: d.ok ? "checkmark" : symboleDefi(d.cle))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(d.ok ? Theme.surOlive : Theme.encre)
                        .frame(width: 34, height: 34)
                        .background(d.ok ? Theme.olive : Theme.creux, in: Circle())
                    VStack(alignment: .leading, spacing: 5) {
                        Text(d.nom).font(.subheadline.weight(.semibold))
                        ProgressView(value: Double(d.fait), total: Double(max(1, d.but))).tint(Theme.olive)
                        if d.cle == defi { Text(d.suite).font(.caption).foregroundStyle(Theme.encre.opacity(0.75)) }
                    }
                    Text(d.ok ? "+\(PasseSaisonRegles.gainDefiSemaine) XP" : "\(d.fait) / \(d.but)")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(d.ok ? Theme.oliveTexte : Theme.gris)
                }
                // Le défi touché ressort ; les autres gardent leur place.
                .padding(d.cle == defi ? 10 : 0)
                .background(d.cle == defi ? Pastel.sable.fond.opacity(0.6) : .clear, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(d.cle == defi ? -10 : 0)
                .padding(.vertical, d.cle == defi ? 6 : 0)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(16)
        .carteOlive(22)
    }

    private var bilans: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Bilans de saison").font(.subheadline.weight(.semibold))
                Spacer()
                Text(modele.passees.isEmpty ? "ta saison en cours" : "en cours et passées").font(.caption).foregroundStyle(Theme.gris)
            }
            ForEach(modele.saisonsDuBilan) { x in
                Button {
                    if let b = modele.bilan(x.saison) { bilan = BilanOuvert(bilan: b) }
                } label: {
                    HStack {
                        Text(x.enCours ? x.saison.nom : "\(x.saison.nom) \(x.saison.annee)").font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("\(x.enCours ? "En cours · " : "")palier \(x.palier)").font(.caption).foregroundStyle(Theme.gris)
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if x.id != modele.saisonsDuBilan.last?.id { Divider() }
            }
        }
        .padding(16)
        .carteOlive(22)
    }
}

/// Le bilan d'une saison : ce que chaque geste a rapporté, les récompenses. `nouvelle` : celui de la saison qui vient de se
/// terminer, montré une fois à l'ouverture de la suivante.
struct FeuilleBilanSaison: View {
    let bilan: BilanSaison
    let nouvelle: Bool
    @Environment(\.dismiss) private var fermer

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(bilan.enCours ? "Saison en cours" : "Saison terminée") · \(bilan.periode)").font(.caption.weight(.semibold)).opacity(0.9)
                        Text("Saison \(bilan.saison.nom) \(String(bilan.saison.annee))").font(.title2.weight(.bold))
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("\(bilan.palier)").font(.system(size: 48, weight: .heavy, design: .rounded)).monospacedDigit()
                            Text("palier sur \(PasseSaisonRegles.paliers) · \(nombreFr(bilan.xp)) XP").font(.subheadline)
                        }
                    }
                    .foregroundStyle(Theme.encre)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                    .carteOlive(26)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(bilan.chiffres) { c in
                            VStack(alignment: .leading, spacing: 4) {
                                // Les symboles n'ont pas tous la même hauteur : une place égale, pour des tuiles alignées.
                                Image(systemName: c.symbole).font(.subheadline).foregroundStyle(Theme.gris).frame(height: 20)
                                Text(c.valeur).font(.system(size: 24, weight: .bold, design: .rounded)).monospacedDigit()
                                Text(c.libelle).font(.caption).foregroundStyle(Theme.gris)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .carteOlive(18)
                            .accessibilityElement(children: .combine)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Récompenses").font(.subheadline.weight(.semibold))
                        if bilan.recompenses.isEmpty {
                            Text("Aucune encore : la première (\(PasseSaisonRegles.recompenses[0].nom)) arrive au palier \(PasseSaisonRegles.recompenses[0].palier).")
                                .font(.footnote).foregroundStyle(Theme.gris)
                        } else {
                            ForEach(bilan.recompenses) { r in
                                Label(r.nom, systemImage: r.sorte == .badge ? "trophy.fill" : "circle.hexagongrid.fill").font(.subheadline)
                            }
                        }
                        if let p = bilan.prochaine { Text(p).font(.footnote).foregroundStyle(Theme.gris) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .carteOlive(22)

                    if nouvelle {
                        Text("La saison \(Saison.de(Jours.jour()).nom) commence : les paliers repartent de zéro, tes récompenses restent.")
                            .font(.footnote).foregroundStyle(Theme.gris)
                        Button { fermer() } label: { Text("C'est parti").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6) }
                            .buttonStyle(BoutonOlive())
                    }
                }
                .padding(16)
            }
            .background(Theme.fond)
            .navigationTitle("Bilan de saison")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { fermer() }.fontWeight(.semibold) } }
        }
    }
}

/// Le bilan de la saison qui vient de se terminer, montré une fois (sur Séance ou Profil), jamais pendant une séance.
private struct BilanEnAttente: ViewModifier {
    @Environment(Application.self) private var application
    @State private var modele: ModeleSaison?
    @State private var bilan: BilanSaison?

    func body(content: Content) -> some View {
        content
            .task { if modele == nil { modele = ModeleSaison(application: application); montrer() } }
            .onChange(of: application.version) { _, _ in modele?.actualiser(); montrer() }
            .sheet(item: Binding(get: { bilan.map { BilanAffiche(bilan: $0) } }, set: { if $0 == nil { bilan = nil } }), onDismiss: { modele?.bilanVu() }) { o in
                FeuilleBilanSaison(bilan: o.bilan, nouvelle: true)
            }
    }

    private struct BilanAffiche: Identifiable {
        var id: String { bilan.saison.id }
        let bilan: BilanSaison
    }

    private func montrer() {
        guard bilan == nil, let modele, let s = modele.bilanAMontrer, application.entrainement?.seance == nil, let b = modele.bilan(s) else { return }
        bilan = b
    }
}

extension View {
    func bilanDeSaisonEnAttente() -> some View { modifier(BilanEnAttente()) }
}
