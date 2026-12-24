import SwiftUI
import AskesisCoeur

/// Un programme de Progrès › Muscu ouvert : son en-tête, et sa dernière séance en détail.
struct ProgrammeOuvert: Identifiable {
    let programme: ProgresMuscu.Programme
    let derniere: Carnet.DetailSeance
    var id: String { programme.id }
}

/// La fenêtre d'un programme : comme l'appli ne garde pas l'historique des versions d'un programme, c'est la composition réelle
/// de la dernière séance faite sous ce nom, avec les charges réellement soulevées.
struct FeuilleProgrammeProgres: View {
    let ouvert: ProgrammeOuvert
    @Environment(\.dismiss) private var fermer

    var body: some View {
        let p = ouvert.programme
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(p.surtitre.uppercased()).font(.caption.weight(.semibold)).opacity(0.9)
                        Text(p.nom).font(.system(size: 28, weight: .bold, design: .rounded))
                        Text(p.sous).font(.subheadline).opacity(0.95)
                        HStack(spacing: 8) {
                            ForEach(p.puces, id: \.self) { puce in
                                Text(puce)
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color.white.opacity(0.22), in: Capsule())
                            }
                        }
                        .padding(.top, 2)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                    .background(LinearGradient(colors: [Color(red: 0.39, green: 0.40, blue: 0.95), Color(red: 0.05, green: 0.58, blue: 0.53)], startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                ForEach(ouvert.derniere.blocs) { bloc in
                    Section {
                        ForEach(bloc.exercices) { exercice in
                            ExerciceDeSeancePassee(exercice: exercice)
                        }
                    } header: {
                        if bloc.superset { Text("Superset") } else if bloc.id == ouvert.derniere.blocs.first?.id { Text(p.noteDerniere) }
                    }
                }
                if ouvert.derniere.blocs.first?.superset == true {
                    Section { Text(p.noteDerniere).font(.footnote).foregroundStyle(.secondary) }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Programme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("Fermer") { fermer() }.fontWeight(.semibold) } }
        }
    }
}
