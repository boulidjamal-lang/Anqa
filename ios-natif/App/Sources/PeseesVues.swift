import SwiftUI
import AskesisCoeur

/// Toutes les pesées, la plus récente d'abord. Toucher l'une la corrige, la glisser l'efface ; le + en note une d'un autre jour.
struct FeuillePesees: View {
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @State private var edition: SaisieRapide?
    @State private var aEffacer: Pesees.Pesee?
    /// Les quinze derniers mois d'abord : un compte de plusieurs années s'ouvre aussi vite.
    @State private var combien = 15

    private var mois: [Pesees.Mois] {
        _ = application.version
        return application.depot?.pesees(aujourdHui: application.aujourdHui()) ?? []
    }

    var body: some View {
        let mois = mois
        NavigationStack {
            List {
                if mois.isEmpty {
                    Text("Aucune pesée pour l'instant. Note la première avec le +.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.gris)
                }
                ForEach(mois.prefix(combien)) { m in
                    Section(m.titre) {
                        ForEach(m.pesees) { p in ligne(p) }
                    }
                }
                if mois.count > combien {
                    Button("Voir les mois d'avant") { combien += 24 }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Tes pesées")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fermer") { fermer() } }
                ToolbarItem(placement: .primaryAction) {
                    Button { ouvrir(Jours.decaler(application.aujourdHui(), application.depot?.pesee(application.aujourdHui()) == nil ? 0 : -1)) } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Noter une pesée d'un autre jour")
                }
            }
            .sheet(item: $edition) { saisie in
                FeuilleSaisieRapide(saisie: saisie) { saisie, verifie in
                    application.depot?.valider(saisie, jour: application.aujourdHui(), aujourdHui: application.aujourdHui(), verifie: verifie) ?? .invalide
                }
            }
            .confirmeEffacer($aEffacer)
        }
    }

    private func ouvrir(_ jour: String) { edition = application.depot?.saisiePesee(jour: jour, aujourdHui: application.aujourdHui()) }

    private func ligne(_ p: Pesees.Pesee) -> some View {
        Button { ouvrir(p.jour) } label: {
            HStack(spacing: 10) {
                Text(p.date).foregroundStyle(Theme.encre)
                Spacer(minLength: 8)
                if !p.ecart.isEmpty {
                    Text(p.ecart).font(.footnote).foregroundStyle(Theme.gris).monospacedDigit()
                }
                Text(p.texte)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.encre)
                    .monospacedDigit()
                    .frame(minWidth: 74, alignment: .trailing)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Corrige cette pesée")
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button { aEffacer = p } label: { Label("Effacer", systemImage: "trash") }.tint(Theme.alerte)
        }
        .accessibilityAction(named: "Effacer") { aEffacer = p }
    }
}

private struct ConfirmeEffacer: ViewModifier {
    @Binding var pesee: Pesees.Pesee?
    let apres: () -> Void
    @Environment(Application.self) private var application

    func body(content: Content) -> some View {
        content.alert("Effacer cette pesée ?", isPresented: Binding(get: { pesee != nil }, set: { if !$0 { pesee = nil } }), presenting: pesee) { p in
            Button("Effacer", role: .destructive) {
                withAnimation { application.depot?.effacerPesee(jour: p.jour) }
                pesee = nil
                apres()
            }
            Button("Annuler", role: .cancel) { pesee = nil }
        } message: { p in
            Text("\(p.date) : \(p.texte).\(application.depot?.compositionLe(p.jour) == true ? " La masse grasse et le muscle mesurés avec elle partent aussi." : "") Ta balance ne la remettra pas.")
        }
    }
}

extension View {
    /// Demande avant d'effacer une pesée ; `apres` une fois que c'est fait.
    func confirmeEffacer(_ pesee: Binding<Pesees.Pesee?>, apres: @escaping () -> Void = {}) -> some View { modifier(ConfirmeEffacer(pesee: pesee, apres: apres)) }

    /// « Cette pesée est à toi ? » : une pesée arrivée de la balance ou de Santé loin du poids habituel.
    func demandeDesPesees() -> some View { modifier(DemandePesees()) }
}

private struct DemandePesees: ViewModifier {
    @Environment(Application.self) private var application
    @State private var question: Pesees.Question?

    func body(content: Content) -> some View {
        content
            .task(id: application.questionPesees) {
                guard let q = application.questionPesees else { question = nil; return }
                // Une feuille ouverte par-dessus l'app empêcherait la question de se montrer : elle attend qu'on revienne aux onglets.
                while !Task.isCancelled && uneFeuilleEstOuverte() { try? await Task.sleep(for: .seconds(1)) }
                if !Task.isCancelled { question = q }
            }
            .alert(question?.titre ?? "", isPresented: Binding(get: { question != nil }, set: { if !$0 { question = nil } }), presenting: question) { _ in
                Button("Oui, la garder") { application.repondrePesees(garder: true) }
                Button("Non, l'ignorer", role: .cancel) { application.repondrePesees(garder: false) }
            } message: { q in Text(q.texte) }
    }
}
