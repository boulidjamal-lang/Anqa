import SwiftUI
import AskesisCoeur

/// L'aperçu d'un programme avant de le démarrer : ses exercices, et « Commencer la séance ».
struct FeuilleProgramme: View {
    let apercu: Carnet.ApercuProgramme
    let demarrer: () -> Void
    let modifier: () -> Void
    @Environment(\.dismiss) private var fermer

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(apercu.surtitre.uppercased()).font(.caption.weight(.semibold)).opacity(0.85)
                        Text(apercu.titre).font(.system(size: 28, weight: .bold, design: .rounded))
                        if !apercu.groupes.isEmpty {
                            Text(apercu.groupes).font(.subheadline).opacity(0.9)
                        }
                        HStack(spacing: 8) {
                            ForEach(apercu.puces, id: \.self) { Puce(texte: $0) }
                        }
                    }
                    .foregroundStyle(Color.white)
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(TeintesProgrammes.degrade(apercu.rang), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                Section {
                    if apercu.lignes.isEmpty {
                        Text("Ce programme n'a pas encore d'exercice.").foregroundStyle(.secondary)
                    }
                    ForEach(apercu.lignes) { ligne in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(ligne.nom)
                            Text(ligne.detail).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .listStyle(.insetGrouped)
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
                .buttonStyle(.borderedProminent)
                .foregroundStyle(Theme.surAccent)
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
        }
    }
}

/// Le détail d'une séance passée : ses chiffres, puis chaque exercice série par série.
struct FeuilleSeancePassee: View {
    let detail: Carnet.DetailSeance
    let supprimer: () -> Void
    @Environment(\.dismiss) private var fermer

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
                Section {
                    LabeledContent("Temps", value: detail.temps)
                    LabeledContent("Séries", value: String(detail.series))
                    LabeledContent("Volume total", value: detail.volume)
                    LabeledContent("Records") {
                        HStack(spacing: 6) {
                            if detail.records > 0 { Image(systemName: "trophy.fill") }
                            Text(String(detail.records))
                        }
                        .foregroundStyle(detail.records > 0 ? Theme.glucides : Color.secondary)
                    }
                    if !detail.groupes.isEmpty {
                        LabeledContent("Muscles", value: detail.groupes.map(Bibliotheque.nomGroupe).joined(separator: ", "))
                    }
                }
                .monospacedDigit()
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
                Section {
                    Button("Supprimer cette séance", role: .destructive, action: supprimer)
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
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                GridRow {
                    ForEach(Array(exercice.colonnes.enumerated()), id: \.offset) { _, colonne in
                        Text(colonne).font(.caption).foregroundStyle(.secondary)
                    }
                }
                ForEach(exercice.lignes) { ligne in
                    GridRow {
                        ForEach(Array(ligne.cellules.enumerated()), id: \.offset) { rang, cellule in
                            Text(cellule)
                                .font(.subheadline)
                                .fontWeight(ligne.top && rang == 1 ? .bold : .regular)
                                .foregroundStyle(ligne.top && rang == 1 ? Theme.accent : Color.primary)
                                .monospacedDigit()
                                .opacity(ligne.fait ? 1 : 0.4)
                        }
                    }
                }
            }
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
                VStack(spacing: 6) {
                    Text("SÉANCE TERMINÉE").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Text(bilan.titre).font(.title2.weight(.bold)).multilineTextAlignment(.center)
                }
                .padding(.top, 28)
                VStack(spacing: 2) {
                    Text(bilan.tonnage)
                        .font(.system(size: 64, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.accent)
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
                                Image(systemName: "trophy.fill").foregroundStyle(Theme.glucides)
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
                    .background(Theme.carte, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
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
            .buttonStyle(.borderedProminent)
            .foregroundStyle(Theme.surAccent)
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
            Text(valeur).font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit()
            Text(unite).font(.caption).foregroundStyle(.secondary)
            Text(titre).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
