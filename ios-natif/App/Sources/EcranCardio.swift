import SwiftUI
import UIKit
import AskesisCoeur

/// Le dessin d'un sport : son pictogramme, sa couleur et le dégradé de sa fenêtre (ceux de l'appli web).
enum SportsCardio {
    static func symbole(_ type: String) -> String {
        switch type {
        case "course": return "figure.run"
        case "cyclisme": return "figure.outdoor.cycle"
        case "natation": return "figure.pool.swim"
        case "marche_rapide": return "figure.walk"
        case "rameur": return "figure.rower"
        case "hiit": return "bolt.fill"
        case "foot": return "soccerball"
        default: return "heart"
        }
    }

    /// « #f97316 » → la couleur.
    static func couleur(_ hexa: String) -> Color {
        Color(uiColor: UIColor(hexa: UInt32(hexa.dropFirst(), radix: 16) ?? 0x6366F1))
    }

    private static let degrades: [String: (UInt32, UInt32)] = [
        "course": (0xEA580C, 0xDB2777), "cyclisme": (0x2563EB, 0x0891B2), "natation": (0x0E7490, 0x2563EB), "marche_rapide": (0x047857, 0x65A30D),
        "rameur": (0x4338CA, 0x0E7490), "hiit": (0xDC2626, 0xC026D3), "foot": (0x7C3AED, 0x2563EB)
    ]

    static func degrade(_ type: String) -> LinearGradient {
        let (a, b) = degrades[type] ?? (0x0F766E, 0x1E3A8A)
        return LinearGradient(colors: [Color(uiColor: UIColor(hexa: a)), Color(uiColor: UIColor(hexa: b))], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// Les intensités en niveaux de gris : plus c'est intense, plus c'est franc (blanc en sombre, noir en clair).
enum TeintesIntensite {
    private static func couleur(_ clair: UInt32, _ sombre: UInt32) -> Color {
        Color(uiColor: UIColor { traits in UIColor(hexa: traits.userInterfaceStyle == .dark ? sombre : clair) })
    }

    /// Les trois intensités en orange, de plus en plus soutenu (la couleur du cardio) ; en sombre, l'intense est la plus claire.
    static func fond(_ n: Double) -> Color {
        n >= 3 ? couleur(0xC2410C, 0xFDBA74) : n >= 2 ? couleur(0xF97316, 0xF97316) : couleur(0xFED7AA, 0x9A3412)
    }

    static func texte(_ n: Double) -> Color {
        n >= 2 ? couleur(0xFFFFFF, 0x1C0A02) : couleur(0x431407, 0xFFEDD5)
    }
}

/// Un demi-cercle tracé de la gauche vers la droite ; `part` : ce qui en est tracé, de 0 à 1.
struct DemiArc: Shape {
    var part: Double

    var animatableData: Double {
        get { part }
        set { part = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var chemin = Path()
        let rayon = min(rect.width / 2, rect.height)
        chemin.addArc(center: CGPoint(x: rect.midX, y: rect.maxY), radius: rayon, startAngle: .degrees(180), endAngle: .degrees(180 + 180 * max(0, min(1, part))), clockwise: false)
        return chemin
    }
}

/// La semaine de cardio : les minutes qui comptent sur un arc (300 minutes le remplissent, un repère à 150), le
/// détail par intensité, et où on en est de l'objectif.
struct CarteCardio: View {
    let ecran: Calculs.EcranCardio
    private let epaisseur: CGFloat = 18

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(ecran.surtitre.uppercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(Calculs.EcranCardio.titre)
                    .font(.title3.weight(.bold))
            }
            arc
                .frame(maxWidth: 300)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(JSONValeur.chaineJS(ecran.minutes)) minutes actives cette semaine, \(ecran.conseil)")
            HStack(spacing: 8) {
                ForEach(Array(ecran.puces.enumerated()), id: \.offset) { rang, puce in
                    HStack(spacing: 6) {
                        Circle().fill(TeintesIntensite.fond(Double(rang + 1))).frame(width: 9, height: 9)
                        Text(puce.nom).foregroundStyle(.secondary)
                        Text(puce.minutes).fontWeight(.semibold).monospacedDigit()
                    }
                    .font(.caption)
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.07), in: Capsule())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(puce.nom) : \(puce.minutes) minutes")
                }
            }
            Text(ecran.phrase)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var arc: some View {
        ZStack(alignment: .bottom) {
            DemiArc(part: 1)
                .stroke(Color.primary.opacity(0.12), style: StrokeStyle(lineWidth: epaisseur, lineCap: .round))
            DemiArc(part: ecran.part)
                .stroke(LinearGradient(colors: [Color(uiColor: UIColor(hexa: 0xA78BFA)), Color(uiColor: UIColor(hexa: 0x22D3EE)), Color(uiColor: UIColor(hexa: 0x34D399))], startPoint: .leading, endPoint: .trailing),
                        style: StrokeStyle(lineWidth: epaisseur, lineCap: .round))
                .opacity(ecran.part > 0 ? 1 : 0)
            // Le repère de l'objectif (150 minutes), posé sur l'arc.
            GeometryReader { g in
                let rayon = min(g.size.width / 2, g.size.height), angle = Double.pi * (1 - ecran.repere)
                Circle()
                    .fill(Theme.carte)
                    .overlay { Circle().strokeBorder(Color.primary, lineWidth: 2.5) }
                    .frame(width: 12, height: 12)
                    .position(x: g.size.width / 2 + rayon * cos(angle), y: g.size.height - rayon * sin(angle))
            }
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(JSONValeur.chaineJS(ecran.minutes))
                        .font(.system(size: 52, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("min")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
                Text(ecran.conseil)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(epaisseur / 2)
        .aspectRatio(2, contentMode: .fit)
    }
}

/// « Plus longue sortie », « Meilleure allure ».
struct TuileCardio: View {
    let tuile: Calculs.EcranCardio.Tuile
    let symbole: String
    let teinte: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tuile.titre)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(tuile.valeur)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text(tuile.unite)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text(tuile.detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 86, alignment: .topLeading)
        .padding(14)
        .background(alignment: .topTrailing) {
            Image(systemName: symbole)
                .font(.title2)
                .foregroundStyle(teinte.opacity(0.55))
                .padding(12)
                .accessibilityHidden(true)
        }
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Les minutes de chaque jour de la semaine.
struct BarresCardio: View {
    let barres: [Calculs.EcranCardio.Barre]
    private static let jours = ["lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche"]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Calculs.EcranCardio.parJour)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(barres) { barre in
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(barre.minutes == 0 ? Color.primary.opacity(0.12) : Theme.accent)
                            .frame(maxWidth: 22)
                            .frame(height: barre.hauteur)
                        Text(barre.lettre)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(Self.jours[min(max(barre.rang, 0), 6)]) : \(JSONValeur.chaineJS(barre.minutes)) minutes")
                }
            }
            .frame(height: 78, alignment: .bottom)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Une séance cardio dans la liste : le sport, sa note, sa durée et son allure, le jour — et à droite sa distance
/// (ou sa durée) et son intensité.
struct LigneCardio: View {
    let ligne: Calculs.EcranCardio.Ligne

    var body: some View {
        let couleur = SportsCardio.couleur(ligne.couleur)
        HStack(spacing: 12) {
            Image(systemName: SportsCardio.symbole(ligne.type))
                .font(.body.weight(.semibold))
                .foregroundStyle(couleur)
                .frame(width: 40, height: 40)
                .background(couleur.opacity(0.16), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(ligne.titre)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                Text(ligne.resume)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Text(ligne.date)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 5) {
                Text(ligne.valeur)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .monospacedDigit()
                Text(ligne.intensite)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .foregroundStyle(TeintesIntensite.texte(ligne.niveau))
                    .background(TeintesIntensite.fond(ligne.niveau), in: Capsule())
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Ouvre la séance pour la modifier")
    }
}

/// Séance › Cardio : la semaine, le bouton d'ajout, les records, les dernières séances mois par mois.
struct SectionsCardio: View {
    let ecran: Calculs.EcranCardio
    let ajouter: () -> Void
    let ouvrir: (Calculs.EcranCardio.Ligne) -> Void

    var body: some View {
        Section {
            CarteCardio(ecran: ecran)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        }
        Section {
            Button(action: ajouter) {
                Label(Calculs.EcranCardio.ajouter, systemImage: "plus")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(Theme.surAccent)
                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
        if ecran.tuiles.count == 2 {
            Section {
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        TuileCardio(tuile: ecran.tuiles[0], symbole: "trophy.fill", teinte: Color(uiColor: UIColor(hexa: 0xF97316)))
                        TuileCardio(tuile: ecran.tuiles[1], symbole: "stopwatch.fill", teinte: Color(uiColor: UIColor(hexa: 0x22D3EE)))
                    }
                    BarresCardio(barres: ecran.barres)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
        }
        Section(Calculs.EcranCardio.dernieres) {
            if let vide = ecran.vide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            ForEach(ecran.lignes) { ligne in
                // Le mois que cette séance ouvre, et son total.
                if let mois = ligne.mois {
                    HStack {
                        Text(mois.prefix(1).uppercased() + mois.dropFirst())
                            .fontWeight(.semibold)
                        Spacer()
                        Text(ligne.totalMois ?? "")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .font(.footnote)
                    .listRowBackground(Color.primary.opacity(0.05))
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                }
                Button {
                    ouvrir(ligne)
                } label: {
                    LigneCardio(ligne: ligne)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// La fenêtre « Séance cardio » : l'activité, la durée, la distance, l'intensité, le jour, une note — la dépense
/// estimée et l'allure se recalculent en direct.
struct FeuilleCardio: View {
    let modele: ModeleSeance
    @State var saisie: SaisieCardio
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @State private var avis: Avis?
    @FocusState private var champ: Champ?

    private enum Champ { case duree, distance, note }

    /// Ce que la fenêtre a à dire : un refus (il manque la durée), ou une question (la vitesse étonne).
    private enum Avis {
        case refus(String)
        case question(String)

        var texte: String {
            switch self {
            case .refus(let t), .question(let t): return t
            }
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let heros = modele.heros(saisie) {
                    Section {
                        EnTeteCardio(heros: heros, type: saisie.type)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }
                Section("Activité") {
                    Flux(espace: 8) {
                        ForEach(Cardio.types, id: \.self) { type in
                            activite(type)
                        }
                    }
                    .padding(.vertical, 4)
                }
                Section {
                    LabeledContent("Durée") {
                        HStack(spacing: 6) {
                            TextField("30", text: $saisie.duree)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                                .focused($champ, equals: .duree)
                            Text("min").foregroundStyle(.secondary)
                        }
                    }
                    if let unite = saisie.unite {
                        LabeledContent("Distance (facultatif)") {
                            HStack(spacing: 6) {
                                TextField("—", text: $saisie.distance)
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .focused($champ, equals: .distance)
                                Text(unite).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("Intensité") {
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(1...3, id: \.self) { n in
                            intensite(n)
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10))
                }
                Section {
                    DatePicker("Date", selection: date, in: ...(Self.milieu(application.aujourdHui()) ?? Date()), displayedComponents: .date)
                    TextField("Note (facultatif)", text: $saisie.note)
                        .focused($champ, equals: .note)
                        .submitLabel(.done)
                        .onSubmit { champ = nil }
                } footer: {
                    Text("Comptée dans ta dépense du jour, comme les autres séances.")
                }
                if saisie.edition != nil {
                    Section {
                        Button("Supprimer la séance", role: .destructive) {
                            modele.supprimer(saisie)
                            fermer()
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(saisie.titre)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Annuler") { fermer() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Enregistrer") { enregistrer() }
                        .fontWeight(.semibold)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { champ = nil }.fontWeight(.semibold)
                }
            }
            // La journée de la séance s'ouvre quand son jour change, comme dans l'appli web.
            .onChange(of: saisie.jour) { _, _ in modele.preparer(saisie) }
            .onChange(of: saisie.note) { _, note in
                if note.utf16.count > 80 { saisie.note = String(decoding: Array(note.utf16.prefix(80)), as: UTF16.self) }
            }
            .alert(saisie.titre, isPresented: Binding(get: { avis != nil }, set: { ouverte in if !ouverte { avis = nil } }), presenting: avis) { avis in
                switch avis {
                case .refus:
                    Button("OK", role: .cancel) {}
                case .question:
                    Button(SaisieCardio.quandMeme) { enregistrer(verifie: true) }
                    Button(SaisieCardio.corriger, role: .cancel) {}
                }
            } message: { avis in
                Text(avis.texte)
            }
        }
    }

    /// Le jour de la séance, pour le sélecteur de date (jamais après aujourd'hui).
    private var date: Binding<Date> {
        Binding(get: { Self.milieu(saisie.jour.isEmpty ? application.aujourdHui() : saisie.jour) ?? Date() },
                set: { saisie.jour = Jours.jour($0) })
    }

    /// Le milieu d'un jour écrit AAAA-MM-JJ, au calendrier de l'appareil.
    private static func milieu(_ jour: String) -> Date? {
        let parties = jour.split(separator: "-").compactMap { Int($0) }
        guard parties.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parties[0], month: parties[1], day: parties[2], hour: 12))
    }

    private func activite(_ type: String) -> some View {
        let choisie = saisie.type == type
        return Button {
            saisie.choisir(type: type)
        } label: {
            // Une icône et un nom côte à côte, à leur taille : dans une ligne de formulaire, un « Label » range son
            // titre dans la colonne des titres de la liste, et la pastille s'étire en hauteur.
            HStack(spacing: 6) {
                Image(systemName: SportsCardio.symbole(type))
                Text(Cardio.noms[type] ?? type)
            }
            .font(.subheadline.weight(.medium))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundStyle(choisie ? Theme.surAccent : Color.primary)
            .background(choisie ? Theme.accent : Color.primary.opacity(0.08), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(choisie ? .isSelected : [])
    }

    private func intensite(_ n: Int) -> some View {
        let choisie = saisie.intensite == Double(n)
        return Button {
            saisie.intensite = Double(n)
        } label: {
            VStack(spacing: 6) {
                HStack(spacing: 4) {
                    ForEach(1...3, id: \.self) { k in
                        Circle()
                            .fill(k <= n ? Color.primary : Color.primary.opacity(0.18))
                            .frame(width: 7, height: 7)
                    }
                }
                Text(Cardio.intensites[n - 1])
                    .font(.subheadline.weight(.semibold))
                Text(Cardio.aides[n - 1])
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 86, alignment: .top)
            .padding(.horizontal, 6)
            .padding(.vertical, 10)
            .background(choisie ? Theme.accent.opacity(0.16) : Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(choisie ? Theme.accent : Color.clear, lineWidth: 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(choisie ? .isSelected : [])
    }

    private func enregistrer(verifie: Bool = false) {
        champ = nil
        switch modele.enregistrer(saisie, verifie: verifie) {
        case .faite: fermer()
        case .refus(let texte): avis = .refus(texte)
        case .question(let texte): avis = .question(texte)
        }
    }
}

/// L'en-tête de la fenêtre : l'activité sur son dégradé, la dépense estimée, la durée, la distance et l'allure.
struct EnTeteCardio: View {
    let heros: Depot.HerosCardio
    let type: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(heros.surtitre.uppercased())
                .font(.caption.weight(.semibold))
                .opacity(0.85)
            Text(heros.titre)
                .font(.title2.weight(.bold))
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(heros.depense)
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("kcal")
                    .font(.headline)
                    .opacity(0.85)
            }
            Text(heros.detail)
                .font(.subheadline)
                .opacity(0.92)
                .monospacedDigit()
            if let intensite = heros.intensite {
                Puce(texte: intensite)
                    .padding(.top, 2)
            }
        }
        .foregroundStyle(Color.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(alignment: .topTrailing) {
            Image(systemName: SportsCardio.symbole(type))
                .font(.system(size: 54))
                .foregroundStyle(Color.white.opacity(0.24))
                .padding(16)
                .accessibilityHidden(true)
        }
        .background(SportsCardio.degrade(type), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
