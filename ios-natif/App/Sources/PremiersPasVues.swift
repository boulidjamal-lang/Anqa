import SwiftUI
import AskesisCoeur

/// La carte « Premiers pas » du haut de Repas : un anneau d'avancement, quelques étapes qui se cochent toutes seules, chacune
/// menant à ce qu'elle décrit (« Faire › » tant qu'elle n'est pas faite), et les astuces à revoir. Masquable ; réaffichable
/// depuis Profil.
struct CartePremiersPas: View {
    let premiersPas: PremiersPas
    let masquer: () -> Void
    let faire: (String) -> Void
    var revoirAstuces: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                anneau
                VStack(alignment: .leading, spacing: 2) {
                    Text(premiersPas.titre).font(.system(size: 17, weight: .heavy))
                    Text(premiersPas.sousTitre).font(.system(size: 13)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Button(premiersPas.boutonMasquer, action: masquer)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .buttonStyle(.plain)
            }
            // Chaque étape mène à ce qu'elle décrit, faite ou non : une étape cochée se refait ou se revoit.
            ForEach(premiersPas.etapes) { e in
                Button { faire(e.cle) } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle().strokeBorder(e.fait ? Theme.accent : Color.secondary.opacity(0.4), lineWidth: 2)
                                .background(Circle().fill(e.fait ? Theme.accent : Color.clear))
                            if e.fait { Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(.white) }
                        }
                        .frame(width: 22, height: 22)
                        .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(e.titre).font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(e.fait ? Color.secondary : Color.primary)
                                .strikethrough(e.fait, color: .secondary)
                            Text(e.sous).font(.system(size: 12.5)).foregroundStyle(Color.secondary)
                        }
                        Spacer(minLength: 8)
                        if e.fait {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color(uiColor: .tertiaryLabel))
                                .accessibilityHidden(true)
                        } else {
                            Text("Faire ›")
                                .font(.system(size: 13, weight: .bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Theme.accent.opacity(0.14), in: Capsule())
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityValue(e.fait ? "fait" : "à faire")
                .accessibilityHint(e.fait ? "Y retourner" : "Le faire maintenant")
            }
            // Les astuces de chaque écran : elles se relancent d'ici (`pp-visite`).
            Text("Des astuces s'affichent dans chaque écran la première fois. **[Les revoir](askesis:astuces)**")
                .font(.system(size: 12.5))
                .foregroundStyle(Color.secondary)
                .tint(Theme.accent)
                .fixedSize(horizontal: false, vertical: true)
                .environment(\.openURL, OpenURLAction { _ in
                    revoirAstuces()
                    return .handled
                })
                .padding(.top, 2)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(uiColor: .secondarySystemGroupedBackground)))
    }

    private var anneau: some View {
        let part = premiersPas.etapes.isEmpty ? 0 : Double(premiersPas.faites) / Double(premiersPas.etapes.count)
        return ZStack {
            Circle().stroke(Color.secondary.opacity(0.2), lineWidth: 5)
            Circle().trim(from: 0, to: part).stroke(Theme.accent, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
            Text("\(premiersPas.faites)/\(premiersPas.etapes.count)").font(.system(size: 12, weight: .heavy)).monospacedDigit()
        }
        .frame(width: 46, height: 46)
        .accessibilityHidden(true)
    }
}

/// « Par où veux-tu commencer ? » : juste après le questionnaire d'accueil, trois centres d'intérêt.
struct FeuilleInterets: View {
    @Environment(Application.self) private var application
    @State private var choisis: Set<String> = Set(PremiersPas.interets)

    private let lignes: [(cle: String, titre: String, sous: String, symbole: String)] = [
        ("nutrition", "Ma nutrition", "Calories, protéines, repas", "fork.knife"),
        ("muscu", "Ma musculation", "Programmes, séances, progression", "dumbbell.fill"),
        ("cardio", "Mon cardio", "Course, vélo, natation, pas", "figure.run")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Par où veux-tu commencer ?").font(.system(size: 24, weight: .heavy))
            Text("Tu pourras tout utiliser ensuite : c'est juste pour savoir quoi te montrer en premier.")
                .font(.callout).foregroundStyle(.secondary)
            ForEach(lignes, id: \.cle) { l in
                let actif = choisis.contains(l.cle)
                Button {
                    if actif { choisis.remove(l.cle) } else { choisis.insert(l.cle) }
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: l.symbole)
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(actif ? Color.white : Theme.accent)
                            .frame(width: 42, height: 42)
                            .background(actif ? Theme.accent : Theme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l.titre).font(.system(size: 17, weight: .bold))
                            Text(l.sous).font(.system(size: 13)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: actif ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 22))
                            .foregroundStyle(actif ? Theme.accent : Color.secondary.opacity(0.5))
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(uiColor: .secondarySystemGroupedBackground)))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(actif ? Theme.accent : Color.clear, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(actif ? .isSelected : [])
            }
            Spacer(minLength: 8)
            Button {
                application.choisirInterets(Array(choisis))
            } label: {
                Text("C'est parti")
                    .font(.system(size: 17, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(Theme.accent))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .disabled(choisis.isEmpty)
            .opacity(choisis.isEmpty ? 0.5 : 1)
        }
        .padding(20)
        .presentationDetents([.large])
        .interactiveDismissDisabled(false)
    }
}
