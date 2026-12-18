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
                            .offset(x: 14, y: -6)
                    }
                    .background(TeintesProgrammes.degrade(apercu.rang), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                Section {
                    if apercu.lignes.isEmpty {
                        Text("Ce programme n'a pas encore d'exercice.").foregroundStyle(.secondary)
                    }
                    ForEach(apercu.lignes) { ligne in
                        Button {
                            fiche = ExerciceOuvert(id: ligne.exerciceId)
                        } label: {
                            HStack(spacing: 10) {
                                VignetteExercice(exerciceId: ligne.exerciceId, groupe: ligne.groupe, taille: 46)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(ligne.nom)
                                    Text(ligne.detail).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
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

/// Le détail d'une séance passée : ses chiffres, puis chaque exercice série par série.
struct FeuilleSeancePassee: View {
    let detail: Carnet.DetailSeance
    /// Rien : la séance ne se supprime pas d'ici (ouverte depuis la fiche d'un exercice).
    let supprimer: (() -> Void)?
    @Environment(\.dismiss) private var fermer
    @Environment(Application.self) private var application

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        if !detail.surtitre.isEmpty {
                            Text(detail.surtitre.uppercased()).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        }
                        Text(detail.titre).font(.system(size: 28, weight: .bold, design: .rounded))
                        Text(detail.date).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
                }
                // Les chiffres de la séance, en tuiles.
                Section {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        TuileStat(symbole: "clock.fill", couleurs: Degrade.teal, valeur: detail.temps, libelle: "Durée")
                        TuileStat(symbole: "square.stack.3d.up.fill", couleurs: Degrade.indigo, valeur: String(detail.series), libelle: detail.series > 1 ? "Séries" : "Série")
                        TuileStat(symbole: "scalemass.fill", couleurs: Degrade.bleu, valeur: detail.volume, libelle: "Volume total")
                        TuileStat(symbole: "trophy.fill", couleurs: detail.records > 0 ? Degrade.or : Degrade.gris, valeur: String(detail.records), libelle: detail.records > 1 ? "Records" : "Record")
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                if !detail.groupes.isEmpty {
                    Section {
                        HStack(alignment: .top, spacing: 12) {
                            TuileIcone(symbole: "figure.strengthtraining.traditional", couleurs: Degrade.rose)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Muscles").font(.caption).foregroundStyle(.secondary)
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
            }
        }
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
                        .foregroundStyle(Theme.glucides)
                        .background(Theme.glucides.opacity(0.14), in: Capsule())
                    }
                }
            }
            if let tempo = exercice.tempo {
                Text("TEMPO \(tempo)").font(.caption).foregroundStyle(.secondary)
            }
            TableauSeries(colonnes: exercice.colonnes, lignes: exercice.lignes)
            if let note = exercice.note {
                Text("Note : \(note)").font(.footnote).foregroundStyle(.secondary)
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
                // Olive fête la séance, l'haltère au-dessus de la tête.
                HStack(spacing: 12) {
                    Olive(humeur: .joyeuse, accessoire: .haltere, taille: 104)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Séance bouclée !")
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundStyle(Theme.encre)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                        Text(bilan.titre)
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundStyle(Pastel.lavande.texte)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16)
                .tuilePastel(.lavande, rayon: 28)
                .padding(.top, 20)
                .accessibilityElement(children: .combine)
                VStack(spacing: 2) {
                    Text(bilan.tonnage)
                        .font(.system(size: 60, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.encre)
                    Text(bilan.unite).font(.headline).foregroundStyle(.secondary)
                    if let ecart = bilan.ecart {
                        Text(ecart)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(bilan.hausse ? Theme.accent : Theme.alerte)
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
                                    .foregroundStyle(Pastel.beurre.texte)
                                    .frame(width: 40, height: 40)
                                    .background(Theme.carte, in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(record.nom).font(.subheadline.weight(.semibold))
                                    Text(record.texte).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .tuilePastel(.beurre, rayon: 24)
                }
                if !bilan.groupes.isEmpty {
                    Text(bilan.groupes.map(Bibliotheque.nomGroupe).joined(separator: " · "))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, 20)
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
