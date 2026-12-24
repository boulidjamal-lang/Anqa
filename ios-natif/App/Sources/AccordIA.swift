import SwiftUI
import AskesisCoeur

/// L'accord pour envoyer à Gemini, demandé avant le premier envoi (Apple l'exige, règle 5.1.2) : l'alerte se pose sur
/// l'écran qui lance l'analyse — une alerte sur l'écran du dessous n'apparaîtrait pas par-dessus une feuille ouverte.
private struct QuestionAccordIA: ViewModifier {
    @Environment(Application.self) private var application

    func body(content: Content) -> some View {
        content.alert("Envoyer à Gemini ?", isPresented: Binding(get: { application.accordIAEnAttente }, set: { _ in })) {
            Button("J'accepte") { application.repondreAccordIA(true) }
            Button("Non merci", role: .cancel) { application.repondreAccordIA(false) }
        } message: {
            Text(ClientIA.questionAccord)
        }
    }
}

extension View {
    func accordIA() -> some View { modifier(QuestionAccordIA()) }
}

/// L'alerte « L'IA n'est pas activée sur ton compte. » et ses semblables.
private struct AlerteIA: ViewModifier {
    let message: String?
    let fermer: () -> Void

    func body(content: Content) -> some View {
        content.alert("IA", isPresented: Binding(get: { message != nil }, set: { if !$0 { fermer() } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
    }
}

extension View {
    func alerteIA(_ message: String?, fermer: @escaping () -> Void) -> some View { modifier(AlerteIA(message: message, fermer: fermer)) }
}

/// Une réponse de l'IA : le texte de la période, de la journée ou des idées de repas, dans une carte.
struct SortieIA: View {
    let texte: String

    var body: some View {
        Text(texte)
            .font(.callout)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .textSelection(.enabled)
    }
}

/// « Idées de l'IA selon mes macros » : deux idées de repas, leurs macros d'emblée, les ingrédients repliés derrière un toucher.
struct SectionIdeesIA: View {
    let modele: ModeleIdeesRepas
    @Environment(\.ecranDeDemonstration) private var demonstration

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text("Des idées de repas ou collations pour compléter tes macros du jour, sans dépasser ton objectif.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button {
                    Task { await modele.chercher() }
                } label: {
                    Label("Idées de l'IA selon mes macros", systemImage: "sparkles")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(BoutonOlive())
                .disabled(modele.etat == .enCours)
                switch modele.etat {
                case .repos:
                    EmptyView()
                case .enCours:
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Recherche de recettes…").font(.footnote).foregroundStyle(.secondary)
                    }
                case .texte(let t):
                    SortieIA(texte: t)
                case .idees(let idees):
                    ForEach(idees) { idee in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(idee.nom).font(.headline)
                            Text(idee.meta).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                            Button {
                                withAnimation(.snappy) { modele.basculer(idee.id) }
                            } label: {
                                Label(idee.boutonIngredients, systemImage: modele.ideeOuverte == idee.id ? "chevron.up" : "chevron.down")
                                    .font(.footnote.weight(.semibold))
                                    .toucherLarge(8)
                            }
                            .buttonStyle(.borderless)
                            if modele.ideeOuverte == idee.id {
                                VStack(alignment: .leading, spacing: 2) {
                                    ForEach(Array(idee.ingredients.enumerated()), id: \.offset) { _, ingredient in
                                        Text(ingredient).font(.footnote)
                                    }
                                }
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text("Idées de l'IA")
        }
        .accordIA()
        .alerteIA(modele.alerteIA) { modele.oublierAlerteIA() }
        .task {
            // Pour les captures : les idées sont demandées d'elles-mêmes, la première dépliée.
            guard demonstration == "idees" else { return }
            await modele.chercher()
            modele.basculer(0)
        }
    }
}
