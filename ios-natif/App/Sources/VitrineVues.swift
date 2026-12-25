import SwiftUI
import AskesisCoeur

/// Le haut de Profil : la carte d'identité et les trois chiffres en grand (la grille de régularité est dans Progrès › Résumé).
struct SectionVitrineProfil: View {
    @Environment(Application.self) private var application
    @State private var modele: ModeleVitrine?
    @State private var modifier = false
    @Environment(\.colorScheme) private var schema
    @Environment(\.ecranDeDemonstration) private var demonstration

    var body: some View {
        // Toujours une section visible : sans ligne, SwiftUI n'exécute jamais le `.task` qui crée le modèle.
        Section {
            if let modele {
                CarteIdentite(modele: modele) { modifier = true }
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                    .sheet(isPresented: $modifier) { FeuilleProfilPerso(modele: modele) }
                HStack(spacing: 8) {
                    chiffre(modele.chiffres.dAffilee, "d'affilée")
                    chiffre(modele.chiffres.seances, "séances")
                    chiffre(modele.chiffres.joursSuivis, "jours suivis")
                }
                .padding(.top, 4)
                .padding(.bottom, 8)
                .accessibilityElement(children: .combine)
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        } header: {
            Text("Ma vitrine")
        }
        .task {
            if modele == nil { modele = ModeleVitrine(application: application) }
            if demonstration == "profil-modif" { try? await Task.sleep(for: .milliseconds(600)); modifier = true }
        }
        .onChange(of: application.version) { _, _ in modele?.rafraichir() }
    }

    private func chiffre(_ n: Int, _ legende: String) -> some View {
        VStack(spacing: 2) {
            Text("\(n)")
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundStyle(Theme.encre)
                .monospacedDigit()
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(legende)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.gris)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .tuilePastel(.sable, rayon: 20)
    }
}

/// La régularité sur 20 semaines : une case par jour, plus foncée quand l'objectif du jour est atteint.
struct GrilleRegularite: View {
    let regularite: Vitrine.Regularite
    /// Le titre « Régularité » au-dessus de la grille (sans lui quand la section a déjà ce titre).
    var titre = true

    var body: some View {
        let r = regularite
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                if titre { Text(r.titre).font(.system(size: 15, weight: .bold)) }
                Spacer()
                Text(r.resume).font(.system(size: 12.5)).foregroundStyle(Theme.gris)
            }
            // 20 semaines en colonnes, du lundi au dimanche en lignes.
            HStack(spacing: 3) {
                ForEach(0..<20, id: \.self) { semaine in
                    VStack(spacing: 3) {
                        ForEach(0..<7, id: \.self) { jour in
                            let i = semaine * 7 + jour
                            if i < r.cases.count { case_(r.cases[i]) } else { Color.clear.aspectRatio(1, contentMode: .fit) }
                        }
                    }
                }
            }
            HStack {
                ForEach(Array(r.mois.enumerated()), id: \.offset) { _, m in
                    Text(m).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(Theme.gris).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            HStack(spacing: 4) {
                Spacer()
                Text("Moins").font(.system(size: 10.5)).foregroundStyle(Theme.gris)
                ForEach(1...3, id: \.self) { n in RoundedRectangle(cornerRadius: 2).fill(teinte(n)).frame(width: 10, height: 10) }
                Text("objectif atteint").font(.system(size: 10.5)).foregroundStyle(Theme.gris)
            }
            .accessibilityHidden(true)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Régularité : \(r.resume)")
    }

    @ViewBuilder
    private func case_(_ c: Vitrine.Regularite.Case) -> some View {
        if c.vide {
            Color.clear.aspectRatio(1, contentMode: .fit)
        } else {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(teinte(c.niveau))
                .aspectRatio(1, contentMode: .fit)
                .overlay { if c.aujourdHui { RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(Theme.encre.opacity(0.7), lineWidth: 1.2) } }
        }
    }

    private func teinte(_ niveau: Int) -> Color {
        switch niveau {
        case 1: return Theme.olive.opacity(0.3)
        case 2: return Theme.olive.opacity(0.6)
        case 3: return Theme.olive
        default: return Theme.creux
        }
    }
}

/// Un badge en tuile : son médaillon, son nom, où on en est.
struct TuileBadge: View {
    let badge: Vitrine.Badge
    var fond = Theme.fond

    var body: some View {
        VStack(spacing: 8) {
            Medaillon(badge: badge, taille: 54)
            Text(badge.nom).font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.encre).lineLimit(1).minimumScaleFactor(0.8)
            Text(badge.detail).font(.system(size: 11.5)).foregroundStyle(Theme.gris).multilineTextAlignment(.center).lineLimit(2)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .carteOlive(20, fond: fond)
        .accessibilityElement(children: .combine)
        .accessibilityValue(badge.ok ? "gagné" : "pas encore")
    }
}

/// Le palier et les badges, ouverts depuis le palier de l'écran du jour : où j'en suis dans la saison (un toucher ouvre le
/// passe de saison), puis tous les badges, ceux gagnés et les autres (un toucher explique chacun).
struct FeuillePalierBadges: View {
    /// Ouverte depuis le passe de saison : la carte du palier n'y ramène pas une seconde fois.
    var depuisLePasse = false
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @State private var vitrine: ModeleVitrine?
    @State private var saison: ModeleSaison?
    @State private var badgeOuvert: Vitrine.Badge?
    @State private var passeOuvert = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let saison { entete(saison.passe) }
                    if let vitrine {
                        badges(vitrine.badges)
                    } else {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
                    }
                }
                .padding(16)
            }
            .background(Theme.fond)
            .navigationTitle("Palier et badges")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { fermer() }.fontWeight(.semibold) } }
            .sheet(item: $badgeOuvert) { b in FeuilleBadge(badge: b) }
            .sheet(isPresented: $passeOuvert) {
                if let saison { FeuillePasseSaison(modele: saison) }
            }
        }
        .task {
            if vitrine == nil { vitrine = ModeleVitrine(application: application) }
            if saison == nil { saison = ModeleSaison(application: application) }
        }
        .onChange(of: application.version) { _, _ in
            vitrine?.rafraichir()
            saison?.actualiser()
        }
    }

    private func entete(_ p: PasseSaison) -> some View {
        let xp = { (n: Int) in JSONValeur.nombreFr(Double(n), decimales: 0) }
        let suite = p.palier >= PasseSaisonRegles.paliers
            ? "Dernier palier atteint : bravo !"
            : "Encore \(xp(p.xpAvantSuivant)) XP pour le palier \(p.palier + 1)" + (p.prochaineRecompense.map { " · \($0.nom) au palier \($0.palier)" } ?? "")
        return Button { passeOuvert = true } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    Text("\(p.palier)")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.fond)
                        .frame(width: 60, height: 60)
                        .background(Theme.encre, in: Circle())
                        .background(Circle().fill(Pastel.sable.ombre).offset(y: 3))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Palier \(p.palier) sur \(PasseSaisonRegles.paliers)")
                            .font(.system(size: 19, weight: .heavy, design: .rounded))
                            .foregroundStyle(Theme.encre)
                        Text("Saison \(p.saison.nom) · \(xp(p.xp)) XP")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.gris)
                    }
                    Spacer(minLength: 4)
                    if !depuisLePasse { Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Theme.gris) }
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.creux)
                        Capsule().fill(Theme.olive).frame(width: max(8, g.size.width * Double(p.pourcentage) / 100))
                    }
                }
                .frame(height: 10)
                Text(suite).font(.footnote).foregroundStyle(Theme.encre)
                Text(p.reste > 1 ? "Fin de la saison dans \(p.reste) jours" : "Dernier jour de la saison")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.gris)
            }
            .padding(18)
            .carteOlive(26)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!depuisLePasse)
        .accessibilityElement(children: .combine)
        .accessibilityHint(depuisLePasse ? "" : "Ouvre le passe de saison")
        .accessibilityRemoveTraits(depuisLePasse ? .isButton : [])
    }

    private func badges(_ liste: [Vitrine.Badge]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Badges").font(.system(size: 21, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre)
                Spacer()
                Text("\(liste.filter(\.ok).count) sur \(liste.count) gagnés")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.gris)
                    .monospacedDigit()
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(liste) { b in
                    Button { badgeOuvert = b } label: { TuileBadge(badge: b, fond: Theme.carte) }
                        .buttonStyle(.plain)
                }
            }
        }
    }
}

/// Un médaillon : à l'encre sur sable s'il est gagné (en olive pour un badge de saison), gris sinon ; la couleur du métal en liseré.
struct Medaillon: View {
    let badge: Vitrine.Badge
    let taille: CGFloat

    private var symbole: String {
        if !badge.couleurs.isEmpty { return "trophy.fill" }
        switch badge.cle {
        case "serie": return "flame.fill"
        case "seances": return "dumbbell.fill"
        case "cible": return "target"
        case "record": return "trophy.fill"
        case "eau": return "drop.fill"
        case "marathon": return "figure.run"
        case "gymbro": return "person.2.fill"
        default: return "bolt.fill"
        }
    }

    /// Bronze, argent, or, platine, légende.
    static let metaux: [Color] = [Color(hex: 0xB4703A), Color(hex: 0x9A9C9C), Color(hex: 0xC99A2E), Color(hex: 0x6F8586), Theme.corail]

    var body: some View {
        let saison = badge.couleurs.count >= 2
        ZStack {
            if !badge.ok {
                // Pas encore gagné : un rond en pointillés, le glyphe en gris.
                Circle().fill(Theme.carte)
                Circle().strokeBorder(Theme.gris.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
            } else if saison {
                Circle().fill(LinearGradient(colors: Degrade.olive, startPoint: .topLeading, endPoint: .bottomTrailing))
            } else {
                Circle().fill(Pastel.sable.ombre).offset(y: 3)
                Circle().fill(Pastel.sable.fond)
            }
            if badge.ok && !badge.valeur.isEmpty {
                Text(badge.valeur).font(.system(size: taille * 0.36, weight: .black, design: .rounded))
                    .foregroundStyle(saison ? Theme.surOlive : Theme.encre).minimumScaleFactor(0.5).lineLimit(1)
            } else {
                Image(systemName: symbole).font(.system(size: taille * 0.4, weight: .bold))
                    .foregroundStyle(!badge.ok ? Theme.gris.opacity(0.7) : saison ? Theme.surOlive : Theme.encre)
            }
        }
        .frame(width: taille, height: taille)
        .overlay {
            if badge.ok, badge.niveau > 0 { Circle().strokeBorder(Medaillon.metaux[min(badge.niveau, 5) - 1], lineWidth: 3) }
        }
    }
}

/// L'explication d'un badge : ce qu'il demande, ses niveaux, où on en est.
struct FeuilleBadge: View {
    let badge: Vitrine.Badge
    @Environment(\.dismiss) private var fermer

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Medaillon(badge: badge, taille: 96)
                        .padding(.top, 8)
                    Text(badge.nom).font(.system(size: 26, weight: .heavy))
                    Text(badge.detail).font(.system(size: 15, weight: .semibold)).foregroundStyle(badge.ok ? Theme.oliveTexte : Theme.gris)
                    Text(badge.explication).font(.callout).multilineTextAlignment(.center).foregroundStyle(Theme.gris).fixedSize(horizontal: false, vertical: true)
                    if let p = badge.progres {
                        VStack(alignment: .leading, spacing: 6) {
                            ProgressView(value: min(1, p.v / max(1, p.but))).tint(Theme.olive)
                            Text("\(JSONValeur.chaineJS(p.v)) / \(JSONValeur.chaineJS(p.but)) \(badge.unite)").font(.footnote).foregroundStyle(Theme.gris).monospacedDigit()
                        }
                    }
                    if !badge.seuils.isEmpty {
                        VStack(spacing: 8) {
                            ForEach(Array(badge.seuils.enumerated()), id: \.offset) { i, seuil in
                                HStack(spacing: 12) {
                                    Circle().fill(i < badge.niveau ? Medaillon.metaux[i] : Theme.gris.opacity(0.2)).frame(width: 22, height: 22)
                                        .overlay { if i < badge.niveau { Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)).foregroundStyle(.white) } }
                                    Text(Vitrine.metaux[i]).font(.system(size: 15, weight: .semibold))
                                    Spacer()
                                    Text("\(seuil) \(badge.unite)").font(.system(size: 14)).foregroundStyle(Theme.gris).monospacedDigit()
                                }
                            }
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.carte))
                    }
                }
                .padding(20)
            }
            .navigationTitle("Badge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fermer") { fermer() } } }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Theme.fond)
    }
}

private extension Color {
    /// Une couleur donnée en hexadécimal (0xRRGGBB).
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
