import SwiftUI
import UIKit
import AskesisCoeur

/// Le dessin d'un sport : son pictogramme.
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
}

/// Les trois intensités en olive, de plus en plus soutenu ; en sombre, l'intense est la plus claire.
enum TeintesIntensite {
    static func fond(_ n: Double) -> Color {
        n >= 3 ? Theme.couleur(clair: 0x55682A, sombre: 0xDCE7AE) : n >= 2 ? Theme.couleur(clair: 0x9DB04F, sombre: 0x9DB04F) : Theme.couleur(clair: 0xD9E0B6, sombre: 0x4F5B28)
    }

    static func texte(_ n: Double) -> Color {
        n >= 3 ? Theme.couleur(clair: 0xFFFFFF, sombre: 0x1B1F0E) : n >= 2 ? Theme.couleur(clair: 0x1B1F0E, sombre: 0x1B1F0E) : Theme.couleur(clair: 0x2C3513, sombre: 0xEEF3D6)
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
                    .foregroundStyle(Theme.gris)
                Text(Calculs.EcranCardio.titre)
                    .font(.title3.weight(.bold))
            }
            arc
                .frame(maxWidth: 300)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(JSONValeur.chaineJS(ecran.minutes)) minutes actives cette semaine, \(ecran.conseil)")
            // En grands textes, elles passent à la ligne au lieu de se couper.
            Flux(espace: 8) {
                ForEach(Array(ecran.puces.enumerated()), id: \.offset) { rang, puce in
                    HStack(spacing: 6) {
                        Circle().fill(TeintesIntensite.fond(Double(rang + 1))).frame(width: 9, height: 9)
                        Text(puce.nom).foregroundStyle(Theme.gris)
                        Text(puce.minutes).fontWeight(.semibold).monospacedDigit()
                    }
                    .font(.caption)
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Theme.creux, in: Capsule())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(puce.nom) : \(puce.minutes) minutes")
                }
            }
            Text(ecran.phrase)
                .font(.footnote)
                .foregroundStyle(Theme.gris)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .carteOlive(22)
    }

    private var arc: some View {
        ZStack(alignment: .bottom) {
            DemiArc(part: 1)
                .stroke(Theme.creux, style: StrokeStyle(lineWidth: epaisseur, lineCap: .round))
            DemiArc(part: ecran.part)
                .stroke(LinearGradient(colors: Degrade.olive, startPoint: .leading, endPoint: .trailing),
                        style: StrokeStyle(lineWidth: epaisseur, lineCap: .round))
                .opacity(ecran.part > 0 ? 1 : 0)
            // Le repère de l'objectif (150 minutes), posé sur l'arc.
            GeometryReader { g in
                let rayon = min(g.size.width / 2, g.size.height), angle = Double.pi * (1 - ecran.repere)
                Circle()
                    .fill(Theme.carte)
                    .overlay { Circle().strokeBorder(Theme.encre, lineWidth: 2.5) }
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
                        .foregroundStyle(Theme.gris)
                }
                Text(ecran.conseil)
                    .font(.caption)
                    .foregroundStyle(Theme.gris)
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
                .foregroundStyle(Theme.gris)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(tuile.valeur)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text(tuile.unite)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.gris)
            }
            Text(tuile.detail)
                .font(.caption)
                .foregroundStyle(Theme.gris)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 86, maxHeight: .infinity, alignment: .topLeading)
        .padding(14)
        .background(alignment: .topTrailing) {
            Image(systemName: symbole)
                .font(.title2)
                .foregroundStyle(teinte.opacity(0.55))
                .padding(12)
                .accessibilityHidden(true)
        }
        .carteOlive(18)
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
                .foregroundStyle(Theme.gris)
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(barres) { barre in
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(barre.minutes == 0 ? Theme.creux : Theme.olive)
                            .frame(maxWidth: 22)
                            .frame(height: barre.hauteur)
                        Text(barre.lettre)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Theme.gris)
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
        .carteOlive(18)
    }
}

/// Une séance cardio dans la liste : le sport, sa note, sa durée et son allure, le jour — et à droite sa distance
/// (ou sa durée) et son intensité.
struct LigneCardio: View {
    let ligne: Calculs.EcranCardio.Ligne

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: SportsCardio.symbole(ligne.type))
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.encre)
                .frame(width: 40, height: 40)
                .background(Theme.creux, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(ligne.titre)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.encre)
                    .lineLimit(1)
                Text(ligne.resume)
                    .font(.footnote)
                    .foregroundStyle(Theme.gris)
                    .monospacedDigit()
                Text(ligne.date + (ligne.deSante ? " · Apple Santé" : ""))
                    .font(.caption)
                    .foregroundStyle(Theme.gris)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 5) {
                Text(ligne.valeur)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.encre)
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

/// La montre et Strava écrivent déjà les séances dans Apple Santé : l'app peut les noter toute seule. L'invitation s'en va une fois
/// l'accès demandé, ou d'un toucher sur sa croix.
private struct InvitationSante: View {
    @Environment(Application.self) private var application
    @AppStorage("invitation-seances-sante") private var refusee = false
    @State private var enCours = false
    @State private var message: String?

    var body: some View {
        if !refusee && application.sourceSante != nil && (!application.santeConnectee || application.seancesSanteAAutoriser) {
            Section {
                HStack(spacing: 10) {
                    LibelleReglage(symbole: "heart.fill", titre: "Une montre, Strava ?", precision: "Tes séances se notent toutes seules avec Apple Santé")
                    Spacer(minLength: 0)
                    if enCours { ProgressView() } else { Button("Relier", action: relier).buttonStyle(.petit) }
                    Button { withAnimation(.snappy) { refusee = true } } label: {
                        Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.gris).toucherLarge(12, cotes: 6)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Ne plus proposer Apple Santé")
                }
            }
            .alert("Apple Santé", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(message ?? "")
            }
        }
    }

    private func relier() {
        enCours = true
        Task {
            if application.santeConnectee { await application.autoriserSeancesSante() } else { message = await application.activerSante() }
            enCours = false
        }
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
                .ligneDeCartes()
        }
        Section {
            Button(action: ajouter) {
                Label(Calculs.EcranCardio.ajouter, systemImage: "plus")
            }
            .buttonStyle(BoutonOlive(hauteur: 52))
            // La place de son relief : la ligne de la liste le couperait.
            .padding(.bottom, 5)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
        InvitationSante()
        if ecran.tuiles.count == 2 {
            Section {
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        TuileCardio(tuile: ecran.tuiles[0], symbole: "trophy.fill", teinte: Theme.olive)
                        TuileCardio(tuile: ecran.tuiles[1], symbole: "stopwatch.fill", teinte: Theme.gris)
                    }
                    .memeHauteur()
                    BarresCardio(barres: ecran.barres)
                }
                .ligneDeCartes()
            }
        }
        Section(Calculs.EcranCardio.dernieres) {
            if let vide = ecran.vide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(Theme.gris)
            }
            ForEach(ecran.lignes) { ligne in
                // Le mois que cette séance ouvre, et son total.
                if let mois = ligne.mois {
                    HStack {
                        Text(mois.prefix(1).uppercased() + mois.dropFirst())
                            .fontWeight(.semibold)
                        Spacer()
                        Text(ligne.totalMois ?? "")
                            .foregroundStyle(Theme.gris)
                            .monospacedDigit()
                    }
                    .font(.footnote)
                    .listRowBackground(Theme.creux)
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
