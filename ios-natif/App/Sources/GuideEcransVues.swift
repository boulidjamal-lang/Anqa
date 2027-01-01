import SwiftUI
import AskesisCoeur

/// « Comment marche cet écran » : à quoi il sert, ce qu'on y voit et ce qu'on peut toucher, avec des morceaux du vrai écran.
struct GuideEcran: Identifiable {
    struct Point {
        let titre: String
        let texte: String
        /// Un morceau du vrai écran (`scripts/images-presentation.sh`) ; sans lui, un numéro.
        var image: String?
    }

    let id: String
    let nom: String
    let but: String
    let points: [Point]

    static let tous = [jour, seance, encours, progres]

    static let jour = GuideEcran(id: "jour", nom: "Jour", but: "Savoir quoi manger jusqu'à ce soir.", points: [
        .init(titre: "Les anneaux", texte: "Pleins : tu as mangé ce qu'il faut. Touche-les pour le détail.", image: "guide-anneaux"),
        .init(titre: "Hector", texte: "Le conseil du moment. Touche la bulle pour lui parler.", image: "guide-hector"),
        .init(titre: "Tes pas et ton eau", texte: "+ et − les comptent ; garde le doigt appuyé pour aller plus vite.", image: "guide-pas"),
        .init(titre: "Tes repas", texte: "Touche un rond pour remplir un repas ou revoir ses aliments.", image: "guide-repas"),
    ])
    static let seance = GuideEcran(id: "seance", nom: "Séance", but: "Savoir quoi faire à la salle aujourd'hui.", points: [
        .init(titre: "Ta semaine", texte: "Ton corps se colore avec tes séries des 7 derniers jours. Vert : le bon volume.", image: "guide-corps"),
        .init(titre: "Ta séance du jour", texte: "Celle de ton programme qui tombe aujourd'hui. Touche « C'est parti ! »."),
        .init(titre: "Tes programmes", texte: "Touche-en un pour le voir ou le changer. « Nouveau programme » est juste dessous."),
        .init(titre: "Tes jours de séance", texte: "Dans les réglages, en haut à droite, avec le repos et les charges."),
    ])
    static let encours = GuideEcran(id: "encours", nom: "une séance", but: "Une seule chose à la fois : la série à faire.", points: [
        .init(titre: "La vidéo", texte: "Le mouvement, en boucle. Touche-la pour les consignes.", image: "guide-video"),
        .init(titre: "La charge et les reps", texte: "Déjà remplies d'après ta dernière fois. Ajuste avec + et −.", image: "guide-charge"),
        .init(titre: "Valider la série", texte: "Le repos démarre tout seul, et sonne même écran verrouillé."),
        .init(titre: "Toute la séance", texte: "En haut à droite : changer l'ordre, retirer ou ajouter un exercice."),
    ])
    static let progres = GuideEcran(id: "progres", nom: "Progrès", but: "Savoir si ça marche, et quoi changer.", points: [
        .init(titre: "Le chemin", texte: "D'où tu pars, où tu en es, où tu vas.", image: "guide-chemin"),
        .init(titre: "Où tu en es", texte: "Le rond, c'est toi. La bande verte, l'idéal. Touche une ligne pour savoir pourquoi.", image: "guide-ligne"),
        .init(titre: "Le conseil", texte: "Un seul, celui qui compte le plus en ce moment."),
    ])
}

/// Le petit bouton en bas de chaque écran, et sa feuille.
struct BoutonGuide: View {
    /// Le moins qu'iOS donne à une ligne de liste : avec deux points de moins, Jour dépassait d'autant et défilait.
    static let hauteur: CGFloat = 44

    let guide: GuideEcran
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var ouvert = false

    var body: some View {
        Button { ouvert = true } label: {
            HStack(spacing: 7) {
                Image(systemName: "questionmark").font(.system(size: 11, weight: .black)).foregroundStyle(Theme.accent)
                    .frame(width: 21, height: 21).background(Theme.carte, in: Circle())
                Text("Comment marche cet écran").font(.system(size: 14, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre)
            }
            .padding(.leading, 6)
            .padding(.trailing, 14)
            .frame(height: 33)
            .background(Theme.creux, in: Capsule())
            .toucherLarge(6)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .sheet(isPresented: $ouvert) { FeuilleGuide(guide: guide) }
        .onAppear { if demonstration == "guide-" + guide.id { ouvert = true } }
    }
}

struct FeuilleGuide: View {
    let guide: GuideEcran
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer

    var body: some View {
        // Tant qu'il reste une chose à faire de la première journée, Hector propose de la reprendre.
        let aFinir = application.premiereJourneeAFinir
        VStack(spacing: 0) {
            ScrollView {
                PageGuide(guide: guide).padding(.horizontal, 22).padding(.top, 30).padding(.bottom, 20)
            }
            Button {
                if aFinir {
                    application.relancerAstuces(ouvrir: false)
                    application.reafficherPremiersPas()
                    application.rappelTouche = "repas"
                }
                fermer()
            } label: {
                Text(aFinir ? "Me guider pas à pas" : "J'ai compris").frame(maxWidth: .infinity, minHeight: 30)
            }
                .buttonStyle(BoutonOlive())
                .padding(.horizontal, 22)
                .padding(.bottom, 14)
        }
        .presentationBackground(Theme.fond)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}

struct PageGuide: View {
    let guide: GuideEcran

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Comment marche " + guide.nom).font(.system(size: 29, weight: .black, design: .rounded)).foregroundStyle(Theme.encre)
                Text(guide.but).font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(Theme.gris)
            }
            ForEach(Array(guide.points.enumerated()), id: \.offset) { k, p in
                HStack(spacing: 15) {
                    Group {
                        if let image = p.image {
                            Image(image).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        } else {
                            Text("\(k + 1)").font(.system(size: 20, weight: .black, design: .rounded)).foregroundStyle(Theme.encre)
                                .frame(width: 46, height: 46).background(Theme.creux, in: Circle())
                        }
                    }
                    .frame(width: 112)
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.titre).font(.system(size: 17, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre)
                        Text(p.texte).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.encre).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Mon profil › Affichage et aide › « Comment marche chaque écran ».
struct PageGuides: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 34) { ForEach(GuideEcran.tous) { PageGuide(guide: $0) } }
                .padding(22)
        }
        .background(Theme.fond.ignoresSafeArea())
        .navigationTitle("Comment ça marche")
        .navigationBarTitleDisplayMode(.inline)
    }
}
