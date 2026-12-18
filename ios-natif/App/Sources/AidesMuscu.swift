import SwiftUI
import AskesisCoeur

/// « Le tempo d'une répétition » : ce que veulent dire les quatre chiffres, et quelques tempos utiles (`modal-tempo`).
struct FeuilleAideTempo: View {
    /// Le tempo de l'exercice ouvert, quand il y en a un (« 3010 ») : décodé en tête.
    let tempo: String
    @Environment(\.dismiss) private var fermer

    private static let etapes: [(chiffre: String, titre: String, texte: String)] = [
        ("1", "Freinage de la charge (phase excentrique)", "Le muscle s'allonge en retenant le poids : la descente au développé couché ou au squat, le retour vers le bas à la traction. Ralentir ce moment est l'un des leviers les plus efficaces pour stimuler le muscle."),
        ("2", "Arrêt en position étirée", "Une pause là où le muscle est le plus long (barre près de la poitrine, bas du squat). Elle supprime l'effet ressort : la remontée vient vraiment du muscle, pas de l'élan."),
        ("3", "Poussée ou tirage (phase concentrique)", "Le muscle se raccourcit et déplace la charge : remonter la barre, se hisser à la traction. On la fait souvent rapide, mais toujours contrôlée."),
        ("4", "Arrêt en position contractée", "Une pause muscle serré, en fin de mouvement. Utile surtout sur les exercices d'isolation pour bien sentir le muscle travailler."),
        ("X", "X : aussi vite que possible", "À la place d'un chiffre, X veut dire « le plus vite possible », en gardant le contrôle et une technique propre. Il sert surtout pour la phase de poussée, quand on cherche de la puissance.")
    ]

    private static let exemples: [(tempo: String, texte: String)] = [
        ("2010", "Le réglage de base pour la prise de muscle : descente sur 2 s, remontée franche."),
        ("3010", "Descente plus lente : idéal pour apprendre un mouvement ou travailler le contrôle."),
        ("3110", "Avec un temps d'arrêt en bas : pas d'élan possible, charge souvent un peu plus légère."),
        ("4010", "Descente très lente : beaucoup de temps sous tension, efficace avec des charges modérées."),
        ("20X0", "Descente contrôlée puis remontée explosive : pour la force et la vitesse."),
        ("2012", "Pause de 2 s muscle contracté : pour l'isolation (curl, élévations, leg extension).")
    ]

    /// Le tempo normalisé : en majuscules, sans espace, tiret, barre ni point ; quatre caractères 0-9 ou X, sinon rien (`normaliserTempo`).
    private var decode: String? {
        let t = tempo.uppercased().filter { !" -/.".contains($0) }
        return t.count == 4 && t.allSatisfy { $0.isNumber || $0 == "X" } ? t : nil
    }

    var body: some View {
        NavigationStack {
            List {
                if let t = decode {
                    let phases = Array(t)
                    let duree = phases.reduce(0.0) { $0 + ($1 == "X" ? 0.5 : Double(String($1)) ?? 0) }
                    Section {
                        HStack(spacing: 0) {
                            ForEach(Array(zip(phases, ["Descente", "Pause bas", "Montée", "Pause haut"]).enumerated()), id: \.offset) { _, paire in
                                VStack(spacing: 2) {
                                    Text(String(paire.0)).font(.system(size: 28, weight: .heavy, design: .rounded)).monospacedDigit()
                                    Text(paire.1).font(.caption2).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                        Text("Environ \(JSONValeur.nombreFr(duree, decimales: 1)) s par répétition, soit \(JSONValeur.nombreFr(duree * 10, decimales: 0)) s pour une série de 10.")
                            .font(.footnote).foregroundStyle(.secondary)
                    } header: {
                        Text("Ton tempo \(t)")
                    }
                }
                Section {
                    ForEach(Self.etapes, id: \.chiffre) { e in
                        HStack(alignment: .top, spacing: 12) {
                            Text(e.chiffre)
                                .font(.system(size: 14, weight: .heavy, design: .rounded))
                                .frame(width: 28, height: 28)
                                .background(Theme.accent.opacity(0.18), in: Circle())
                            VStack(alignment: .leading, spacing: 3) {
                                Text(e.titre).font(.subheadline.weight(.bold))
                                Text(e.texte).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.vertical, 2)
                        .accessibilityElement(children: .combine)
                    }
                } header: {
                    Text("Quatre chiffres")
                } footer: {
                    Text("La durée, en secondes, de chaque moment d'une répétition, dans cet ordre.")
                }
                Section("Quelques tempos utiles") {
                    ForEach(Self.exemples, id: \.tempo) { e in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(e.tempo).font(.system(size: 17, weight: .heavy, design: .rounded)).monospacedDigit().frame(width: 62, alignment: .leading)
                            Text(e.texte).font(.footnote).foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .navigationTitle("Le tempo d'une répétition")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { fermer() } } }
        }
    }
}

/// « Créer une bonne routine » : sept conseils pour construire ses programmes (`aide-routine-modal`).
struct FeuilleAideRoutine: View {
    @Environment(\.dismiss) private var fermer

    private static let etapes: [(titre: String, texte: String)] = [
        ("Choisis ta répartition selon tes jours dispo.", "2–3 jours : Full body (tout le corps à chaque séance). 4 jours : Haut / Bas. 5–6 jours : Push / Pull / Legs. Crée un programme par type de séance (ex. « Haut A », « Bas A »)."),
        ("4 à 7 exercices par séance.", "Commence par les gros mouvements polyarticulaires (squat, développé, rowing, soulevé de terre, tractions), quand tu es frais ; termine par l'isolation (curl, élévations latérales, extensions…)."),
        ("Vise la « zone idéale » pour chaque muscle.", "Environ 10 à 20 séries par muscle et par semaine, sur 2 séances ou plus, 2 à 4 séries par exercice. Suivi dans Progrès › Muscu et pendant la séance."),
        ("Choisis ta fourchette de répétitions.", "5–8 pour la force sur les gros mouvements, 8–12 pour la prise de muscle, 12–20 pour l'endurance, ou pour l'isolation si 8–12 te donne des douleurs. Arrête chaque série à 1–3 répétitions de l'échec."),
        ("Repose-toi assez.", "2–3 min sur les polyarticulaires, 1–2 min sur l'isolation : un repos trop court fait perdre des répétitions."),
        ("Progresse un peu à chaque fois.", "Quand tu atteins le haut de ta fourchette sur toutes les séries, ajoute de la charge (+2,5 kg à la barre, +1 à 2 kg aux haltères). La colonne « Préc. » en séance te rappelle ce que tu as fait la dernière fois."),
        ("Garde la même routine 6 à 12 semaines.", "C'est la répétition qui permet de mesurer ta progression ; change un exercice s'il te fait mal ou si tu stagnes plusieurs semaines.")
    ]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(Self.etapes.enumerated()), id: \.offset) { i, e in
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(i + 1)")
                                .font(.system(size: 14, weight: .heavy, design: .rounded))
                                .frame(width: 28, height: 28)
                                .background(Theme.accent.opacity(0.18), in: Circle())
                            VStack(alignment: .leading, spacing: 3) {
                                Text(e.titre).font(.subheadline.weight(.bold))
                                Text(e.texte).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.vertical, 3)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .navigationTitle("Créer une bonne routine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { fermer() } } }
        }
    }
}
