import SwiftUI
import AskesisCoeur

/// Discuter avec Olive : ses bulles à gauche (avec elle), les tiennes à droite en corail, des questions toutes prêtes au
/// début, et le champ pour lui écrire en bas. Elle répond par l'IA choisie dans Profil, en connaissant ta journée.
struct FeuilleOlive: View {
    let modele: ModeleOlive
    @Environment(\.dismiss) private var fermer
    @State private var texte = ""
    @FocusState private var champActif: Bool

    var body: some View {
        NavigationStack {
            ScrollViewReader { defilement in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(modele.messages) { m in
                            BulleMessage(message: m).id(m.id)
                        }
                        if modele.reflechit {
                            OliveEcrit().id("ecrit")
                        }
                        if !modele.suggestions.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(modele.suggestions, id: \.self) { s in
                                    Button { envoyer(s) } label: {
                                        Text(s)
                                            .font(.system(size: 15, weight: .bold, design: .rounded))
                                            .foregroundStyle(Pastel.lavande.texte)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 9)
                                            .background(Pastel.lavande.fond, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.leading, 46)
                            .transition(.opacity)
                        }
                    }
                    .padding(16)
                }
                .scrollDismissesKeyboard(.interactively)
                .background(Theme.fond.ignoresSafeArea())
                .onChange(of: modele.messages.count) { _, _ in
                    withAnimation(.snappy) { defilement.scrollTo(modele.messages.last?.id, anchor: .bottom) }
                }
                .onChange(of: modele.reflechit) { _, oui in
                    if oui { withAnimation(.snappy) { defilement.scrollTo("ecrit", anchor: .bottom) } }
                }
            }
            .safeAreaInset(edge: .bottom) { saisie }
            .navigationTitle("Olive")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 8) {
                        Olive(humeur: .contente, taille: 30, immobile: true)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Olive").font(.system(size: 16, weight: .heavy, design: .rounded))
                            Text(modele.reflechit ? "écrit…" : "ta coach").font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(Theme.gris)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { fermer() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationBackground(Theme.fond)
    }

    private var saisie: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Écris à Olive…", text: $texte, axis: .vertical)
                .lineLimit(1...5)
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .focused($champActif)
                .submitLabel(.send)
                .onSubmit { envoyer(texte) }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .carteOlive(22)
            Button { envoyer(texte) } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 18, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(Theme.corail, in: Circle())
                    .background(Circle().fill(Theme.corailOmbre).offset(y: 3))
            }
            .buttonStyle(.plain)
            .disabled(texte.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || modele.reflechit)
            .opacity(texte.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || modele.reflechit ? 0.45 : 1)
            .accessibilityLabel("Envoyer à Olive")
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(Theme.fond)
    }

    private func envoyer(_ message: String) {
        let t = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !modele.reflechit else { return }
        texte = ""
        Task { await modele.envoyer(t) }
    }
}

/// Une bulle de la conversation : Olive à gauche sur fond beurre, toi à droite en corail.
private struct BulleMessage: View {
    let message: ModeleOlive.Message

    var body: some View {
        if message.deMoi {
            HStack {
                Spacer(minLength: 48)
                Text(message.texte)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 11)
                    .background(Theme.corail, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .textSelection(.enabled)
            }
        } else {
            HStack(alignment: .bottom, spacing: 8) {
                Olive(humeur: message.erreur ? .concentree : .contente, taille: 38, immobile: true)
                Text(message.texte)
                    .font(.system(size: 16, weight: message.erreur ? .medium : .semibold, design: .rounded))
                    .italic(message.erreur)
                    .foregroundStyle(message.erreur ? Theme.gris : Theme.encre)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 11)
                    .tuilePastel(message.erreur ? .ciel : .beurre, rayon: 22)
                    .textSelection(.enabled)
                Spacer(minLength: 32)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Olive : " + message.texte)
        }
    }
}

/// Olive écrit : trois points qui sautillent à côté d'elle.
private struct OliveEcrit: View {
    @State private var phase = 0
    @Environment(\.accessibilityReduceMotion) private var reduire

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Olive(humeur: .concentree, taille: 38)
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(Pastel.beurre.texte.opacity(0.7))
                        .frame(width: 8, height: 8)
                        .offset(y: !reduire && phase == i ? -4 : 0)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 15)
            .tuilePastel(.beurre, rayon: 22)
            Spacer()
        }
        .accessibilityLabel("Olive écrit")
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(260))
                withAnimation(.easeInOut(duration: 0.22)) { phase = (phase + 1) % 3 }
            }
        }
    }
}

/// Le bouton qui ouvre la conversation, dans la carte d'Olive.
struct BoutonDiscuterOlive: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Discuter avec Olive", systemImage: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Theme.corail, in: Capsule())
                .background(Capsule().fill(Theme.corailOmbre).offset(y: 3))
        }
        .buttonStyle(.plain)
    }
}
