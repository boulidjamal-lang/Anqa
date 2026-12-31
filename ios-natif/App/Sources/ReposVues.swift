import SwiftUI
import AskesisCoeur

/// Le repos, en grand : le temps qui reste dans son anneau, avec Hector ; 15 secondes de moins ou de plus ; ce qui vient ensuite.
struct ReposEnGrand: View {
    let modele: ModeleSeance
    let repos: Entrainement.GrandRepos

    var body: some View {
        VStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Repos").font(.system(size: 28, weight: .black, design: .rounded)).foregroundStyle(Theme.encre).accessibilityAddTraits(.isHeader)
                Text(repos.faite).font(.subheadline).foregroundStyle(Theme.gris).monospacedDigit()
                if let record = repos.record {
                    PastilleDuRecord(texte: record).padding(.top, 5)
                } else if repos.legere {
                    Text("Trop légère pour compter par muscle.").font(.footnote).foregroundStyle(Theme.gris)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)

            HStack(spacing: 14) {
                ajuster("−15", -15, "Repos 15 secondes de moins")
                AnneauDuRepos(modele: modele, duree: repos.duree)
                ajuster("+15", 15, "Repos 15 secondes de plus")
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 170, maxHeight: .infinity)

            HStack(spacing: 12) {
                VignetteExercice(exerciceId: repos.exerciceId, groupe: repos.groupe, taille: 50)
                VStack(alignment: .leading, spacing: 1) {
                    Text(repos.ensuite).font(.system(size: 17, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre).lineLimit(2)
                    Text(repos.detail).font(.subheadline).foregroundStyle(Theme.gris).monospacedDigit().lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .accessibilityElement(children: .combine)
        }
    }

    private func ajuster(_ texte: String, _ delta: Double, _ lu: String) -> some View {
        Button { modele.ajusterRepos(repos.ei, delta) } label: {
            Text(texte)
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundStyle(Theme.encre)
                .frame(width: 56, height: 56)
                .background(Theme.carte, in: Circle())
                .background(Circle().fill(Theme.ombreCarte).offset(y: 3))
                .contentShape(Rectangle().inset(by: -6))
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(lu)
    }
}

/// « Nouveau record · 112 kg estimés sur 1 répétition » : le trophée sautille une fois.
private struct PastilleDuRecord: View {
    let texte: String
    @State private var apparue = false

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "trophy.fill").symbolEffect(.bounce, value: apparue)
            Text(texte).monospacedDigit().lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 14, weight: .heavy, design: .rounded))
        .foregroundStyle(Theme.oliveTexte)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Pastel.olive.fond, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .sensoryFeedback(.success, trigger: apparue)
        .onAppear { apparue = true }
        .accessibilityElement(children: .combine)
    }
}

/// L'anneau se vide avec le temps. Il se lit à chaque seconde, sans refaire l'écran autour de lui.
private struct AnneauDuRepos: View {
    let modele: ModeleSeance
    let duree: String
    @Environment(\.colorScheme) private var schema

    var body: some View {
        GeometryReader { g in
            let cote = min(g.size.width, g.size.height, 244), trait = cote * 0.064
            let compte = modele.compteRepos
            ZStack {
                Circle().stroke(Theme.creuxSurFond, lineWidth: trait)
                Circle()
                    .trim(from: 0, to: max(0.002, 1 - (compte?.part ?? 0)))
                    .stroke(Theme.encre, style: StrokeStyle(lineWidth: trait, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: compte?.part)
                VStack(spacing: 0) {
                    Image(schema == .dark ? "olive-tete-sombre" : "olive-tete").resizable().scaledToFit().frame(height: cote * 0.3)
                    Text(compte?.chrono ?? "")
                        .font(.system(size: cote * 0.26, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.encre)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .contentTransition(.numericText(countsDown: true))
                        .animation(.snappy(duration: 0.25), value: compte?.chrono)
                    Text(duree).font(.system(size: max(12, cote * 0.062), weight: .medium)).foregroundStyle(Theme.gris).monospacedDigit()
                }
                .padding(trait * 1.6)
            }
            .padding(trait / 2)
            .frame(width: cote, height: cote)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Repos")
        .accessibilityValue(modele.compteRepos?.chrono ?? "")
        .accessibilityAddTraits(.updatesFrequently)
    }
}
