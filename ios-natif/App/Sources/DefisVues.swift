import SwiftUI
import AskesisCoeur

/// Les défis entre gymbros : une section en tête de l'onglet « Classement ».
struct SectionDefis: View {
    let modele: ModeleGymbro
    @Binding var quitter: DefiGymbro?

    var body: some View {
        if modele.defisDisponibles {
            Section {
                if modele.defisAffiches.isEmpty {
                    Text("Un exercice, 7 à 30 jours : vos séances font le classement en direct, le premier gagne un badge.")
                        .font(.callout).foregroundStyle(Theme.gris)
                }
                ForEach(modele.defisAffiches) { d in
                    CarteDefi(modele: modele, defi: d, quitter: $quitter)
                }
            } header: {
                HStack {
                    Text("Défis")
                    Spacer()
                    Button { modele.ouvrirNouveauDefi() } label: { Text("Lancer un défi").toucherLarge() }
                        .font(.subheadline.weight(.semibold)).textCase(nil)
                        .foregroundStyle(Theme.accent)
                }
            }
        }
    }
}

/// Un défi : l'exercice, ce qui compte, le temps qui reste, puis le classement (ou l'invitation à le relever).
struct CarteDefi: View {
    let modele: ModeleGymbro
    let defi: DefiGymbro
    @Binding var quitter: DefiGymbro?

    var body: some View {
        let fini = modele.fini(defi)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(defi.exerciceNom).font(.system(size: 17, weight: .bold))
                    Text("\(defi.critere.nom) · \(modele.quand(defi))").font(.caption).foregroundStyle(Theme.gris)
                }
                Spacer()
                if defi.moiAccepte && !fini {
                    Button { quitter = defi } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.gris).font(.system(size: 20)).toucherLarge() }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Quitter le défi")
                }
            }
            if defi.moiAccepte { classement } else { invitation }
        }
        .padding(.vertical, 4)
    }

    private var invitation: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Defis.invitation(defi)).font(.callout)
            HStack {
                Button("Refuser") { Task { await modele.repondreAuDefi(defi, accepter: false) } }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                Spacer()
                Button("Relever le défi") { Task { await modele.repondreAuDefi(defi, accepter: true) } }
                    .buttonStyle(.petit)
            }
        }
    }

    @ViewBuilder
    private var classement: some View {
        let cl = modele.classement(defi)
        ForEach(Array(cl.enumerated()), id: \.element.id) { i, x in
            let (v, u) = Defis.valeur(defi, x.score)
            HStack(spacing: 10) {
                Group {
                    if i == 0 && modele.gagnant(defi, cl) { Image(systemName: "trophy.fill").foregroundStyle(Theme.oliveTexte).accessibilityLabel("Gagnant") } else { Text("\(i + 1)").foregroundStyle(i == 0 ? Theme.oliveTexte : Theme.gris) }
                }
                .font(.system(size: 15, weight: .heavy, design: .rounded)).frame(width: 24)
                BulleGymbro(pseudo: x.pseudo, taille: 30, avatar: x.moi ? nil : modele.profils[x.pseudo.lowercased()]?.avatar)
                Text(x.moi ? "Toi" : "@" + x.pseudo).font(.system(size: 15, weight: x.moi ? .heavy : .semibold))
                Spacer()
                Text("\(v) \(u)").font(.system(size: 15, weight: .bold)).monospacedDigit()
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)
        }
        let attente = defi.membres.filter { !$0.accepte }.count
        if attente > 0 {
            Text("\(attente) invitation\(attente > 1 ? "s" : "") en attente").font(.caption).foregroundStyle(Theme.gris)
        }
    }
}

/// « Lancer un défi » : l'exercice, la durée, ce qui compte, et les gymbros invités.
struct FeuilleNouveauDefi: View {
    let modele: ModeleGymbro
    @Environment(\.dismiss) private var fermer

    private func champ<T>(_ k: WritableKeyPath<BrouillonDefi, T>, _ defaut: T) -> Binding<T> {
        Binding(get: { modele.brouillon?[keyPath: k] ?? defaut }, set: { modele.brouillon?[keyPath: k] = $0 })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Exercice") {
                    TextField("Chercher un exercice…", text: champ(\.recherche, ""))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    ForEach(modele.propositionsDefi) { e in
                        Button {
                            modele.brouillon?.exerciceId = e.id
                        } label: {
                            HStack {
                                Text(e.nom).foregroundStyle(Theme.encre)
                                Spacer()
                                if modele.brouillon?.exerciceId == e.id { Image(systemName: "checkmark").foregroundStyle(Theme.accent) }
                            }
                        }
                        .accessibilityAddTraits(modele.brouillon?.exerciceId == e.id ? .isSelected : [])
                    }
                    if modele.propositionsDefi.isEmpty { Text("Aucun exercice trouvé.").foregroundStyle(Theme.gris) }
                }
                Section("Durée") {
                    Picker("Durée", selection: champ(\.jours, 14)) {
                        ForEach(Defis.durees, id: \.self) { Text("\($0) jours").tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    Picker("Ce qui compte", selection: champ(\.critere, CritereDefi.charge)) {
                        ForEach(CritereDefi.allCases) { Text($0.nom).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: { Text("Ce qui compte") } footer: { Text(modele.explicationDuBrouillon) }
                Section("Défier") {
                    ForEach(modele.amis) { l in
                        Toggle(isOn: Binding(get: { modele.brouillon?.amis.contains(l.pseudo) ?? false }, set: { _ in modele.basculerAmiDuDefi(l.pseudo) })) {
                            HStack(spacing: 10) {
                                BulleGymbro(pseudo: l.pseudo, taille: 28, avatar: modele.profils[l.pseudo.lowercased()]?.avatar)
                                Text("@" + l.pseudo)
                            }
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Lancer un défi")
            .alert("Défi", isPresented: Binding(get: { modele.message != nil }, set: { if !$0 { modele.message = nil } })) {
                Button("OK", role: .cancel) { modele.message = nil }
            } message: {
                Text(modele.message ?? "")
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { BoutonAnnuler() }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lancer") { Task { await modele.lancerDefi() } }.disabled(!modele.peutLancer)
                }
            }
        }
        .gardeLaSaisie(modele.brouillon.map { $0.exerciceId != nil || !$0.amis.isEmpty } ?? false, question: "Abandonner ce défi ?", detail: "Il n'est pas encore lancé.")
    }
}
