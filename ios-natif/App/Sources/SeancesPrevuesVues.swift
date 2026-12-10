import SwiftUI
import AskesisCoeur

/// « Mes séances prévues » (Profil) : la séance d'aujourd'hui, celles des six jours suivants, et les jours de séance (repérés tout seuls,
/// choisis, ou aucun) avec le programme de chaque jour. Toujours à partir d'aujourd'hui, quel que soit le jour affiché dans Repas.
struct SectionSeancesPrevues: View {
    @Environment(Application.self) private var application
    @State private var modele: ModeleSeancesPrevues?

    private static let lettres = ["L", "M", "M", "J", "V", "S", "D"]
    private static let ordre = [1, 2, 3, 4, 5, 6, 0]
    private static let noms = ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]

    var body: some View {
        // Toujours une section visible : sans ligne, SwiftUI n'exécute jamais le `.task` qui crée le modèle.
        Group {
            if let modele {
                aujourdHui(modele)
                if !modele.ecran.avenir.isEmpty { avenir(modele.ecran) }
                jours(modele)
            } else {
                Section {
                    ProgressView().frame(maxWidth: .infinity)
                } header: {
                    Text("Mes séances prévues")
                }
            }
        }
        .task {
            if modele == nil { modele = ModeleSeancesPrevues(application: application) }
        }
        .onChange(of: application.version) { _, _ in modele?.relire() }
    }

    private func ligne(_ l: EcranSeancesPrevues.Ligne, duJour: Bool = false) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(l.jour.uppercased()).font(.system(size: 12, weight: .heavy)).foregroundStyle(duJour ? Color.primary : Color.secondary)
                if !l.heure.isEmpty { Text(l.heure).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary) }
            }
            .frame(width: 52, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                Text(l.nom).font(.subheadline.weight(.bold)).lineLimit(1)
                Text(l.detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 6)
            Text(l.kcal).font(.subheadline.weight(.heavy)).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func aujourdHui(_ modele: ModeleSeancesPrevues) -> some View {
        let e = modele.ecran
        Section {
            if let l = e.aujourdHui { ligne(l, duJour: true) }
            Text(e.noteAujourdHui).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                .id("section-seances")
            if let action = e.actionAujourdHui {
                Button(action) { withAnimation { modele.definirSeanceDuJour(e.aujourdHui == nil) } }
            }
        } header: {
            Text("Mes séances prévues")
        }
    }

    private func avenir(_ e: EcranSeancesPrevues) -> some View {
        Section("À venir") {
            ForEach(e.avenir) { ligne($0) }
        }
    }

    @ViewBuilder
    private func jours(_ modele: ModeleSeancesPrevues) -> some View {
        let e = modele.ecran
        Section {
            Picker("Jours de séance", selection: Binding(get: { e.mode }, set: { m in withAnimation { modele.choisirMode(m) } })) {
                Text("Repérés").tag("auto")
                Text("Choisis").tag("jours")
                Text("Aucun").tag("off")
            }
            .pickerStyle(.segmented)
            if e.mode == "jours" {
                HStack(spacing: 6) {
                    ForEach(Array(Self.ordre.enumerated()), id: \.offset) { i, w in
                        let actif = e.jours.contains(w)
                        Button { withAnimation { modele.basculerJour(w) } } label: {
                            Text(Self.lettres[i])
                                .font(.system(size: 14, weight: .heavy))
                                .frame(maxWidth: .infinity, minHeight: 38)
                                .background(actif ? Theme.accent : Color.primary.opacity(0.08), in: Circle())
                                .foregroundStyle(actif ? Theme.surAccent : Color.primary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Self.noms[w])
                        .accessibilityAddTraits(actif ? .isSelected : [])
                    }
                }
            }
            if !e.note.isEmpty {
                Text(e.note).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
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
}
