import SwiftUI
import AskesisCoeur

/// Les jours de séance (Réglages musculation) : repérés tout seuls, choisis, ou aucun ; « Pas de séance aujourd'hui » pour une exception ; et le
/// programme de chaque jour. La séance du jour et la prochaine sont dans l'onglet Séance : elles ne sont pas redites ici.
struct SectionsJoursDeSeance: View {
    let modele: ModeleSeancesPrevues

    private static let lettres = ["D", "L", "M", "M", "J", "V", "S"]
    private static let noms = ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]
    private static let ordre = [1, 2, 3, 4, 5, 6, 0]

    var body: some View {
        let e = modele.ecran
        Section {
            Picker("Jours de séance", selection: Binding(get: { e.mode }, set: { m in withAnimation { modele.choisirMode(m) } })) {
                Text("Repérés").tag("auto")
                Text("Choisis").tag("jours")
                Text("Aucun").tag("off")
            }
            .pickerStyle(.segmented)
            .id("section-seances")
            if e.mode == "jours" { choix(e.jours) }
            if !e.note.isEmpty {
                Text(e.note).font(.footnote).foregroundStyle(Theme.gris).fixedSize(horizontal: false, vertical: true)
            }
            if let action = e.actionAujourdHui {
                Button(action) { withAnimation { modele.definirSeanceDuJour(e.aujourdHui == nil) } }
            }
        } header: {
            Text("Jours de séance")
        }
        if !e.programmesJours.isEmpty {
            Section {
                ForEach(e.programmesJours) { j in
                    Picker(j.nomJour, selection: Binding(get: { j.choisi ?? "" }, set: { id in withAnimation { modele.choisirProgramme(jour: j.jour, id: id) } })) {
                        Text(j.libelleAuto).tag("")
                        ForEach(e.programmes) { p in Text(p.nom).tag(p.id) }
                    }
                }
            } header: {
                Text("Programme de chaque jour")
            } footer: {
                Text(EcranSeancesPrevues.notePrograms)
            }
        }
    }

    /// Les sept jours, de lundi à dimanche : on touche ceux où l'on s'entraîne.
    private func choix(_ jours: [Int]) -> some View {
        HStack(spacing: 6) {
            ForEach(Self.ordre, id: \.self) { w in
                let actif = jours.contains(w)
                Button { withAnimation { modele.basculerJour(w) } } label: {
                    Text(Self.lettres[w])
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(actif ? Theme.surAccent : Theme.encre)
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .background(actif ? Theme.accent : Theme.creux, in: Circle())
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Self.noms[w])
                .accessibilityAddTraits(actif ? .isSelected : [])
            }
        }
    }
}
