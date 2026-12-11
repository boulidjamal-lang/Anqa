import SwiftUI
import AskesisCoeur

/// Une astuce (`.astuce` du site) : une petite carte juste au-dessus de l'élément qu'elle explique, avec une pointe vers lui.
/// Rien ne s'assombrit, rien ne bloque : on continue d'utiliser l'écran. « Compris » passe à la suivante de l'écran ; la
/// croix les masque toutes pour cet écran.
struct CarteAstuce: View {
    let affichee: AstuceAffichee
    /// Après « Compris » : amène la suivante à l'écran (elle peut être plus bas).
    var defiler: (() -> Void)?
    @Environment(Application.self) private var application

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "lightbulb")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.carte)
                .frame(width: 36, height: 36)
                .background(Color.primary, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(affichee.astuce.titre)
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(Color.primary)
                    .padding(.top, 1)
                Text(affichee.astuce.texte)
                    .font(.system(size: 14.5))
                    .foregroundStyle(Color.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 3)
                HStack(spacing: 10) {
                    Text(affichee.pied)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.secondary)
                    Spacer(minLength: 0)
                    Button {
                        withAnimation(.snappy) { application.noterAstuce(affichee.astuce) }
                        defiler?()
                    } label: {
                        Text("Compris")
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                withAnimation(.snappy) { application.masquerAstuces(comme: affichee.astuce) }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, -10)
            .accessibilityLabel("Masquer les astuces de cet écran")
        }
        .padding(.top, 12)
        .padding(.leading, 14)
        .padding(.trailing, 4)
        .padding(.bottom, 2)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
        // La pointe, vers l'élément expliqué juste en dessous ; elle recouvre le trait du bas de la carte.
        .overlay(alignment: .bottom) {
            ZStack {
                PointeAstuce(ferme: true).fill(Theme.carte)
                PointeAstuce(ferme: false).stroke(Color.primary.opacity(0.08), lineWidth: 1)
            }
            .frame(width: 18, height: 9)
            .offset(y: 8)
            .accessibilityHidden(true)
        }
        .shadow(color: Color.black.opacity(0.14), radius: 14, y: 8)
        .padding(.bottom, 9)
        .accessibilityElement(children: .contain)
    }
}

/// La pointe d'une astuce : un triangle tourné vers le bas (fermé pour le fond, ouvert pour le trait des deux côtés).
struct PointeAstuce: Shape {
    let ferme: Bool

    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        if ferme { p.closeSubpath() }
        return p
    }
}

/// La section d'une liste qui porte l'astuce, juste avant l'élément `id` qu'elle explique ; rien si ce n'est pas elle.
struct SectionAstuce: View {
    let affichee: AstuceAffichee?
    let id: String
    var defiler: (() -> Void)?

    var body: some View {
        if let a = affichee, a.astuce.id == id {
            Section {
                CarteAstuce(affichee: a, defiler: defiler)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .id("astuce")
                    .transition(.opacity.combined(with: .offset(y: 6)))
            }
        }
    }
}

/// La même astuce dans une pile (la séance en cours), juste avant l'élément `id`.
struct EmplacementAstuce: View {
    let affichee: AstuceAffichee?
    let id: String
    var defiler: (() -> Void)?

    var body: some View {
        if let a = affichee, a.astuce.id == id {
            CarteAstuce(affichee: a, defiler: defiler)
                .id("astuce")
                .transition(.opacity.combined(with: .offset(y: 6)))
        }
    }
}

extension ScrollViewProxy {
    /// Amène l'astuce à l'écran, juste assez pour la voir (après « Compris », ou quand les astuces sont relancées).
    func montrerAstuce() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(120))
            withAnimation(.snappy) { scrollTo("astuce") }
        }
    }
}
