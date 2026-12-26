import SwiftUI
import AskesisCoeur

/// L'aperçu d'un programme avant de le démarrer : ses exercices, et « Commencer la séance ».
struct FeuilleProgramme: View {
    let modele: ModeleSeance
    let apercu: Carnet.ApercuProgramme
    let demarrer: () -> Void
    let modifier: () -> Void
    @Environment(\.dismiss) private var fermer
    @State private var fiche: ExerciceOuvert?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(apercu.surtitre.uppercased()).font(.caption.weight(.semibold)).opacity(0.85)
                        Text(apercu.titre).font(.system(size: 28, weight: .bold, design: .rounded)).padding(.trailing, 60)
                        if !apercu.groupes.isEmpty {
                            Text(apercu.groupes).font(.subheadline).opacity(0.9).padding(.trailing, 60)
                        }
                        HStack(spacing: 8) {
                            ForEach(apercu.puces, id: \.self) { Puce(texte: $0) }
                        }
                    }
                    .foregroundStyle(Color.white)
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(alignment: .topTrailing) {
                        CorpsDesGroupes(poids: apercu.poids, femme: modele.femme)
                            .frame(width: 160, height: 210)
                            .offset(x: 14, y: 8)
                    }
                    .background(TeintesProgrammes.degrade(apercu.rang), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                Section {
                    if apercu.lignes.isEmpty {
                        Text("Ce programme n'a pas encore d'exercice.").foregroundStyle(Theme.gris)
                    }
                    ForEach(apercu.lignes) { ligne in
                        Button {
                            fiche = ExerciceOuvert(id: ligne.exerciceId)
                        } label: {
                            HStack(spacing: 10) {
                                VignetteExercice(exerciceId: ligne.exerciceId, groupe: ligne.groupe, taille: 46)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(ligne.nom)
                                    Text(ligne.detail).font(.footnote).foregroundStyle(Theme.gris).monospacedDigit()
                                }
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityHint("Voir la fiche")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .ficheExercice(modele, $fiche)
            .navigationTitle("Ta séance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Fermer") { fermer() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Modifier", action: modifier)
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: demarrer) {
                    Label("Commencer la séance", systemImage: "play.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(BoutonOlive())
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
        }
    }
}

/// Le + de la barre, dans Séance › Musculation : reprendre une séance déjà créée (un programme, avec son aperçu avant de
/// commencer), ou en faire une nouvelle. Ce qu'on choisit s'ouvre une fois cette feuille refermée.
struct FeuilleAjoutSeance: View {
    let modele: ModeleSeance
    /// Commence la séance d'un programme, ou une séance vide (`nil`).
    let demarrer: (String?) -> Void
    let modifier: (String) -> Void
    let creer: () -> Void
    let parIA: () -> Void
    /// Une séance déjà faite, à noter après coup.
    let dejaFaite: (EditionSeance) -> Void
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @State private var apercu: Carnet.ApercuProgramme?

    var body: some View {
        NavigationStack {
            List {
                if !modele.programmes.isEmpty {
                    Section("Une séance déjà créée") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(modele.programmes) { programme in
                                    Button { apercu = modele.apercu(programme.rang) } label: {
                                        VignetteProgramme(programme: programme, femme: modele.femme)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 2)
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                }
                Section("Une nouvelle séance") {
                    Button { demarrer(nil) } label: {
                        LibelleReglage(symbole: "play.fill", titre: "Séance vide", precision: "Tu ajoutes les exercices au fil de la séance")
                    }
                    Button(action: creer) { LibelleReglage(symbole: "plus", titre: "Nouveau programme") }
                    if application.iaPourProgramme {
                        Button(action: parIA) {
                            LibelleReglage(symbole: "sparkles", titre: "Programme par IA", precision: "Construit d'après tes objectifs et ton emploi du temps")
                        }
                    }
                }
                Section {
                    NavigationLink { ChoixSeancePassee(modele: modele, choisir: dejaFaite) } label: {
                        LibelleReglage(symbole: "clock.arrow.circlepath", titre: "Une séance déjà faite", precision: "Oubliée : elle rejoint ton historique, à sa date")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Ajouter une séance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { fermer() } } }
        }
        .presentationDetents(modele.programmes.isEmpty ? [.medium, .large] : [.fraction(0.78), .large])
        .sheet(item: $apercu) { programme in
            FeuilleProgramme(modele: modele, apercu: programme) { demarrer(programme.id) } modifier: { modifier(programme.id) }
        }
    }
}

/// Le détail d'une séance passée : ses chiffres, puis chaque exercice série par série.
struct FeuilleSeancePassee: View {
    /// La séance à l'ouverture ; corrigée d'ici, la feuille montre la nouvelle.
    let detail: Carnet.DetailSeance
    /// De quoi la corriger ; `nil` : elle se regarde seulement.
    var modele: ModeleSeance? = nil
    /// Rien : la séance ne se supprime pas d'ici (ouverte depuis la fiche d'un exercice).
    let supprimer: (() -> Void)?
    @Environment(\.dismiss) private var fermer
    @Environment(Application.self) private var application
    @State private var corrigee: Carnet.DetailSeance?
    @State private var edition: EditionSeance?

    var body: some View {
        let detail = corrigee ?? detail
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        if !detail.surtitre.isEmpty {
                            Text(detail.surtitre.uppercased()).font(.caption.weight(.semibold)).foregroundStyle(Theme.gris)
                        }
                        Text(detail.titre).font(.system(size: 28, weight: .bold, design: .rounded))
                        Text(detail.date).font(.subheadline).foregroundStyle(Theme.gris).monospacedDigit()
                    }
                    .listRowBackground(Color.clear)
                    // À la verticale des titres de sections : dans le coin arrondi de la ligne, la date perdait sa première lettre.
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 8, trailing: 16))
                }
                // Les chiffres de la séance, en tuiles.
                Section {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        TuileStat(symbole: "clock.fill", valeur: detail.temps, libelle: "Durée")
                        TuileStat(symbole: "square.stack.3d.up.fill", valeur: String(detail.series), libelle: detail.series > 1 ? "Séries" : "Série")
                        TuileStat(symbole: "scalemass.fill", valeur: detail.volume, libelle: "Volume total")
                        TuileStat(symbole: "trophy.fill", valeur: String(detail.records), libelle: detail.records > 1 ? "Records" : "Record")
                    }
                    .ligneDeCartes()
                }
                if !detail.groupes.isEmpty {
                    Section {
                        HStack(alignment: .top, spacing: 12) {
                            TuileIcone(symbole: "figure.strengthtraining.traditional")
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Muscles").font(.caption).foregroundStyle(Theme.gris)
                                Text(detail.groupes.map(Bibliotheque.nomGroupe).joined(separator: ", "))
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if !detail.corps.isEmpty {
                    Section {
                        CorpsFaceEtDos(poids: detail.corps, femme: application.sexeFeminin)
                            .frame(height: 230)
                            .frame(maxWidth: 260)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                    }
                    .listRowBackground(Color.clear)
                }
                ForEach(detail.blocs) { bloc in
                    Section {
                        ForEach(bloc.exercices) { exercice in
                            ExerciceDeSeancePassee(exercice: exercice)
                        }
                    } header: {
                        if bloc.superset { Text("Superset") }
                    }
                }
                if let note = detail.note {
                    Section("Note de séance") {
                        Text(note)
                    }
                }
                if let supprimer {
                    Section {
                        Button("Supprimer cette séance", role: .destructive, action: supprimer)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Séance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Fermer") { fermer() }
                }
                if let modele, let id = detail.id {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Corriger") { edition = modele.rang(seance: id).flatMap(modele.correction) }
                    }
                }
            }
            .sheet(item: $edition, onDismiss: relire) { e in
                if let modele { FeuilleEditionSeance(modele: modele, edition: e) }
            }
        }
    }

    private func relire() {
        guard let modele, let id = detail.id, let rang = modele.rang(seance: id) else { return }
        corrigee = modele.detail(rang)
    }
}

struct ExerciceDeSeancePassee: View {
    let exercice: Carnet.DetailSeance.Exercice

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(exercice.nom).font(.headline)
            if !exercice.records.isEmpty {
                HStack(spacing: 6) {
                    ForEach(exercice.records, id: \.self) { record in
                        HStack(spacing: 4) {
                            Image(systemName: "trophy.fill")
                            Text(record)
                        }
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .foregroundStyle(Theme.oliveTexte)
                        .background(Theme.olive.opacity(0.18), in: Capsule())
                    }
                }
            }
            if let tempo = exercice.tempo {
                Text("TEMPO \(tempo)").font(.caption).foregroundStyle(Theme.gris)
            }
            TableauSeries(colonnes: exercice.colonnes, lignes: exercice.lignes)
            if let note = exercice.note {
                Text("Note : \(note)").font(.footnote).foregroundStyle(Theme.gris)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// Le bilan de la séance qui vient de finir : le tonnage, la durée, les séries, les records battus.
struct VueBilan: View {
    let bilan: Entrainement.Bilan
    let fermer: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                // Hector fête la séance, l'haltère à la main.
                HStack(spacing: 12) {
                    Olive(humeur: .joyeuse, pose: .haltere, salue: true, taille: 118)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Séance bouclée !")
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundStyle(Theme.encre)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                        Text(bilan.titre)
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundStyle(Theme.gris)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16)
                .tuilePastel(.hector, rayon: 28)
                .padding(.top, 20)
                .accessibilityElement(children: .combine)
                VStack(spacing: 2) {
                    Text(bilan.tonnage)
                        .font(.system(size: 60, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.encre)
                    Text(bilan.unite).font(.headline).foregroundStyle(Theme.gris)
                    if let ecart = bilan.ecart {
                        Text(ecart)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(bilan.hausse ? Theme.oliveTexte : Theme.alerte)
                            .padding(.top, 6)
                    }
                }
                .accessibilityElement(children: .combine)
                HStack(spacing: 12) {
                    Tuile(valeur: bilan.duree, unite: "min", titre: "Durée")
                    Tuile(valeur: String(bilan.series), unite: bilan.libelleSeries, titre: "Faites")
                    Tuile(valeur: String(bilan.records.count), unite: bilan.libelleRecords, titre: bilan.titreRecords)
                }
                if !bilan.records.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(bilan.records.enumerated()), id: \.offset) { _, record in
                            HStack(spacing: 12) {
                                Image(systemName: "trophy.fill")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(Theme.oliveTexte)
                                    .frame(width: 40, height: 40)
                                    .background(Pastel.olive.fond, in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(record.nom).font(.subheadline.weight(.semibold))
                                    Text(record.texte).font(.footnote).foregroundStyle(Theme.gris).monospacedDigit()
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .carteOlive(24)
                }
                if !bilan.groupes.isEmpty {
                    Text(bilan.groupes.map(Bibliotheque.nomGroupe).joined(separator: " · "))
                        .font(.footnote)
                        .foregroundStyle(Theme.gris)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, 16)
        }
        .background(Theme.fond.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            Button(action: fermer) {
                Text("Terminé").font(.headline).frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(BoutonOlive())
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }
}

struct Tuile: View {
    let valeur: String
    let unite: String
    let titre: String

    var body: some View {
        VStack(spacing: 2) {
            Text(valeur).font(.system(size: 26, weight: .black, design: .rounded)).monospacedDigit().foregroundStyle(Theme.encre)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(unite).font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(Theme.gris)
            Text(titre).font(.system(size: 11, weight: .heavy, design: .rounded)).foregroundStyle(Theme.gris)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 4)
        .carteOlive(20)
        .accessibilityElement(children: .combine)
    }
}
